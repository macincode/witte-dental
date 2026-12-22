import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/tour/data/role_tour_definitions.dart';
import 'package:witte_dental_pms/features/tour/services/app_tour_service.dart';
import 'package:witte_dental_pms/features/tour/widgets/app_tour_overlay.dart';

class _TourTestAuthRepo extends AuthRepository {
  _TourTestAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _TourTestAuthController extends AuthController {
  _TourTestAuthController({required this.roleId, String? staffCategoryName})
    : _staffCategoryName = staffCategoryName ?? 'Pharmacist',
      super(_TourTestAuthRepo());

  @override
  final int roleId;
  final String _staffCategoryName;

  late final User _user = User.fromJson({
    'id': 42,
    'first_name': 'Karthik',
    'surname': 'Rao',
    'email': 'karthik@wittedental.test',
    'role_id': roleId,
    'hospital_id': 1,
    'staff_category_name': _staffCategoryName,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  @override
  User? get currentUser => _user;

  @override
  bool get isSuperAdmin => roleId == AppConstants.roleIdSuperAdmin;

  @override
  bool get isAdmin => roleId == AppConstants.roleIdAdmin;

  @override
  bool get isDoctor => roleId == AppConstants.roleIdDoctor;

  @override
  bool get isStaff => roleId == AppConstants.roleIdStaff;

  @override
  bool get isPatient => roleId == AppConstants.roleIdPatient;

  @override
  String get staffCategoryName => _staffCategoryName;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _TourTestThemeController extends ThemeController {
  final Rx<AppThemeMode> _mode = AppThemeMode.light.obs;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  AppThemeMode get currentThemeMode => _mode.value;

  @override
  void setThemeMode(AppThemeMode mode) {
    _mode.value = mode;
  }
}

void main() {
  tearDown(() {
    AppTourService.isTourActive = false;
    Get.reset();
  });

  testWidgets(
    'AppTourOverlay highlights live drawer and navbar tab slots across themes with Back/Next/Finish',
    (tester) async {
      final themeCtrl = _TourTestThemeController();
      Get
        ..put<ThemeController>(themeCtrl)
        ..put<AuthController>(
          _TourTestAuthController(roleId: AppConstants.roleIdAdmin),
        );

      Future<void> pumpFrames([int count = 6]) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(const Duration(milliseconds: 90));
        }
      }

      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        final scaffoldKey = GlobalKey<ScaffoldState>();
        final drawerBtnKey = GlobalKey();
        final drawerHeaderKey = GlobalKey();
        final drawerMenuKey = GlobalKey();
        final bottomNavKey = GlobalKey();
        var closedCallbackCalled = false;

        Future<void> openDrawer() async {
          final state = scaffoldKey.currentState;
          if (state != null && !state.isDrawerOpen) {
            state.openDrawer();
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        }

        Future<void> closeDrawer() async {
          final state = scaffoldKey.currentState;
          if (state != null && state.isDrawerOpen) {
            state.closeDrawer();
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        }

        final steps = RoleTourDefinitions.adminSteps(
          auth: Get.find<AuthController>(),
          drawerButtonKey: drawerBtnKey,
          drawerHeaderKey: drawerHeaderKey,
          drawerMenuKey: drawerMenuKey,
          bottomNavKey: bottomNavKey,
          openDrawer: openDrawer,
          closeDrawer: closeDrawer,
        );

        await tester.pumpWidget(
          GetMaterialApp(
            theme: theme,
            home: Builder(
              builder: (context) => Scaffold(
                key: scaffoldKey,
                drawer: RoleBasedDrawer(
                  tourHeaderKey: drawerHeaderKey,
                  tourMenuKey: drawerMenuKey,
                ),
                appBar: AppBar(
                  leading: IconButton(
                    key: drawerBtnKey,
                    icon: const Icon(Icons.menu),
                    onPressed: () => scaffoldKey.currentState?.openDrawer(),
                  ),
                  title: const Text('Tour Host'),
                ),
                bottomNavigationBar: KeyedSubtree(
                  key: bottomNavKey,
                  child: NavigationBar(
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.dashboard),
                        label: 'Home',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.calendar_today),
                        label: 'Visits',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.groups),
                        label: 'Patients',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.wallet),
                        label: 'Accounts',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.settings),
                        label: 'Settings',
                      ),
                    ],
                  ),
                ),
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      AppTourOverlay.show(
                        context,
                        tourKey: 'admin_test_tour',
                        steps: steps,
                        markCompletedOnClose: false,
                        onClose: () async {
                          closedCallbackCalled = true;
                          await closeDrawer();
                        },
                      );
                    },
                    child: const Text('Launch Tour'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Launch Tour'));
        await pumpFrames();

        expect(find.text('Open Workspace Drawer'), findsOneWidget);
        expect(find.text('1 of 8'), findsOneWidget);

        // Step 2: Opens the live drawer & highlights Profile & Context Switcher
        await tester.tap(find.text('Next'));
        await pumpFrames();
        expect(scaffoldKey.currentState?.isDrawerOpen, isTrue);
        expect(find.text('Profile & Context Switcher'), findsOneWidget);
        expect(find.text('2 of 8'), findsOneWidget);
        final step2ButtonBg = tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Next'),
            )
            .style
            ?.backgroundColor
            ?.resolve({});
        expect(
          step2ButtonBg,
          theme.colorScheme.primary,
        );

        // Step 3: Highlights Drawer Modules
        await tester.tap(find.text('Next'));
        await pumpFrames();
        expect(find.text('All Clinic Modules in One Deck'), findsOneWidget);
        expect(find.text('3 of 8'), findsOneWidget);

        // Back button returns cleanly to step 2
        await tester.tap(find.text('Back'));
        await pumpFrames();
        expect(find.text('Profile & Context Switcher'), findsOneWidget);

        // Advance to Step 4: Closes Drawer and highlights first Navbar Tab (Home)
        await tester.tap(find.text('Next'));
        await pumpFrames();
        await tester.tap(find.text('Next'));
        await pumpFrames();
        expect(scaffoldKey.currentState?.isDrawerOpen, isFalse);
        expect(find.text('Home Tab'), findsOneWidget);
        expect(find.text('4 of 8'), findsOneWidget);

        // Verify Home Tab card sits directly above the bottom navbar (not at top)
        final navTop = tester.getTopLeft(find.byKey(bottomNavKey)).dy;
        final finishBtnBottom = tester
            .getBottomLeft(find.widgetWithText(FilledButton, 'Next'))
            .dy;
        expect(finishBtnBottom, greaterThan(navTop - 60));
        expect(finishBtnBottom, lessThan(navTop));

        // Skip finishes tour and triggers onClose
        await tester.tap(find.text('Skip'));
        await pumpFrames();
        expect(find.text('Home Tab'), findsNothing);
        expect(closedCallbackCalled, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  test('RoleTourDefinitions produces drawer + navbar steps for all 5 roles', () {
    Future<void> noop() async {}

    final superAdminSteps = RoleTourDefinitions.superAdminSteps(
      drawerButtonKey: GlobalKey(),
      drawerHeaderKey: GlobalKey(),
      drawerMenuKey: GlobalKey(),
      tabBarKey: GlobalKey(),
      topActionsKey: GlobalKey(),
      openDrawer: noop,
      closeDrawer: noop,
      switchTab: (_) async {},
    );
    expect(superAdminSteps.length, 6);
    expect(
      superAdminSteps.map((s) => s.id),
      containsAll(['drawer_trigger', 'drawer_header', 'drawer_modules', 'superadmin_tab_businesses', 'superadmin_tab_plans']),
    );

    final adminAuth = _TourTestAuthController(
      roleId: AppConstants.roleIdAdmin,
    );
    final adminSteps = RoleTourDefinitions.adminSteps(
      auth: adminAuth,
      drawerButtonKey: GlobalKey(),
      drawerHeaderKey: GlobalKey(),
      drawerMenuKey: GlobalKey(),
      bottomNavKey: GlobalKey(),
      openDrawer: noop,
      closeDrawer: noop,
    );
    expect(adminSteps.length, 8);

    final doctorSteps = RoleTourDefinitions.doctorSteps(
      visibleTabLabels: const ['Home', 'Schedule', 'Patients', 'Lab Cases', 'Profile'],
      drawerButtonKey: GlobalKey(),
      drawerHeaderKey: GlobalKey(),
      drawerMenuKey: GlobalKey(),
      bottomNavKey: GlobalKey(),
      openDrawer: noop,
      closeDrawer: noop,
    );
    expect(doctorSteps.length, 8);

    final staffSteps = RoleTourDefinitions.staffSteps(
      categoryName: 'Lab Technician',
      visibleTabs: const [
        (label: 'Home', route: AppConstants.staffDashboard),
        (label: 'Lab Cases', route: AppConstants.labCasesRoute),
        (label: 'Profile', route: AppConstants.profileSecurityRoute),
      ],
      drawerButtonKey: GlobalKey(),
      drawerHeaderKey: GlobalKey(),
      drawerMenuKey: GlobalKey(),
      bottomNavKey: GlobalKey(),
      openDrawer: noop,
      closeDrawer: noop,
    );
    expect(staffSteps.length, 6);
    expect(staffSteps[2].description, contains('Lab Technician'));

    final patientSteps = RoleTourDefinitions.patientSteps(
      hasMultipleFamilyMembers: true,
      visibleTabLabels: const ['Home', 'Visits', 'Clinical', 'Meds', 'Profile'],
      drawerButtonKey: GlobalKey(),
      drawerHeaderKey: GlobalKey(),
      drawerMenuKey: GlobalKey(),
      bottomNavKey: GlobalKey(),
      openDrawer: noop,
      closeDrawer: noop,
    );
    expect(patientSteps.length, 8);
  });

  testWidgets('RoleBasedDrawer exposes App Tour button beside Sign Out', (
    tester,
  ) async {
    Get.put<AuthController>(
      _TourTestAuthController(roleId: AppConstants.roleIdPatient),
    );
    await tester.pumpWidget(
      const GetMaterialApp(home: Scaffold(body: RoleBasedDrawer())),
    );
    await tester.pumpAndSettle();

    expect(find.text('App Tour'), findsOneWidget);
    expect(find.byIcon(Icons.explore_outlined), findsOneWidget);
  });
}
