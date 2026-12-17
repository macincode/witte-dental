import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/app/routes/app_pages.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/navigation/role_based_navigation.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class _NavTestAuthRepo extends AuthRepository {
  _NavTestAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _NavTestAuthController extends AuthController {
  _NavTestAuthController(this._admin) : super(_NavTestAuthRepo());

  final bool _admin;
  final User _user = User.fromJson({
    'id': 1,
    'first_name': 'Dr. Karthik',
    'surname': 'Rao',
    'email': 'admin@wittedental.test',
    'role_id': AppConstants.roleIdAdmin,
    'hospital_id': 1,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  @override
  User? get currentUser => _user;

  @override
  bool get isAdmin => _admin;

  @override
  bool get isAdminStaff => false;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _NavTestThemeController extends ThemeController {
  final Rx<AppThemeMode> _mode = AppThemeMode.pureDark.obs;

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
  tearDown(Get.reset);

  testWidgets(
    'ThemeAwareAppBar and AppLogoDrawerButton render cleanly across all themes',
    (tester) async {
      Get.put<ThemeController>(_NavTestThemeController());

      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        var drawerOpened = false;
        await tester.pumpWidget(
          GetMaterialApp(
            theme: theme,
            home: Scaffold(
              appBar: ThemeAwareAppBar(
                title: 'Clinic Operations',
                subtitle: 'Witte Main Clinic',
                showDrawerLogo: true,
                showThemeToggle: true,
                onOpenDrawer: () => drawerOpened = true,
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Clinic Operations'), findsOneWidget);
        expect(find.text('Witte Main Clinic'), findsOneWidget);
        expect(find.byTooltip('Open menu'), findsOneWidget);
        expect(find.byTooltip('Switch theme'), findsOneWidget);
        expect(find.byType(AppBarActionButton), findsOneWidget);

        await tester.tap(find.byType(AppLogoDrawerButton));
        await tester.pump();
        expect(drawerOpened, isTrue);
      }
    },
  );

  testWidgets(
    'RoleBasedDrawer renders floating workspace card, close trigger, and footer actions',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(true));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: RoleBasedDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Witte Dental'), findsOneWidget);
      expect(find.text('Clinical Workspace'), findsOneWidget);
      expect(find.text('Dr. Karthik Rao'), findsOneWidget);
      expect(find.byTooltip('Close menu'), findsOneWidget);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'HospitalBottomNavBar switches tabs and AdminBottomNavBar gates on admin role',
    (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: const SizedBox.shrink(),
                bottomNavigationBar: HospitalBottomNavBar(
                  selectedIndex: selected,
                  initialIndicatorIndex: 2,
                  onDestinationSelected: (idx) =>
                      setState(() => selected = idx),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.calendar_today_outlined),
                      selectedIcon: Icon(Icons.calendar_today_rounded),
                      label: 'Visits',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.groups_outlined),
                      selectedIcon: Icon(Icons.groups_rounded),
                      label: 'Patients',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.tap(find.text('Visits'));
      await tester.pumpAndSettle();
      expect(selected, 1);

      // Non-admin returns null for AdminBottomNavBar.forCurrentUser()
      Get.put<AuthController>(_NavTestAuthController(false));
      expect(AdminBottomNavBar.forCurrentUser(), isNull);
      Get
        ..reset()
        ..put<AuthController>(_NavTestAuthController(true));
      expect(AdminBottomNavBar.forCurrentUser(), isA<AdminBottomNavBar>());
    },
  );

  testWidgets(
    'HospitalAnimatedTabStack animates tab changes while preserving child state',
    (tester) async {
      var activeTab = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: HospitalAnimatedTabStack(
                  index: activeTab,
                  children: const [
                    Center(child: Text('Tab Zero')),
                    Center(child: Text('Tab One')),
                    Center(child: Text('Tab Two')),
                  ],
                ),
                bottomNavigationBar: HospitalBottomNavBar(
                  selectedIndex: activeTab,
                  onDestinationSelected: (i) => setState(() => activeTab = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.event_outlined),
                      label: 'Visits',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.people_outlined),
                      label: 'Patients',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('Tab Zero'), findsOneWidget);
      await tester.tap(find.text('Visits'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Tab One'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Tab Zero'), findsOneWidget);
    },
  );

  test('Admin navbar routes configure smooth AdminTabRouteTransition', () {
    final adminTabNames = {
      AppConstants.adminHomeScreen,
      AppConstants.adminDashboard,
      AppConstants.appointmentScreen,
      AppConstants.patientScreen,
      AppConstants.billings,
      AppConstants.adminSettingsRoute,
    };
    final matched = AppPages.routes
        .where((r) => adminTabNames.contains(r.name))
        .toList();
    expect(matched.length, adminTabNames.length);
    for (final page in matched) {
      expect(page.customTransition, isA<AdminTabRouteTransition>());
      expect(page.transitionDuration, const Duration(milliseconds: 200));
    }
  });

  testWidgets(
    'HospitalThemeModePicker renders centered icon-only buttons without labels',
    (tester) async {
      final themeCtrl = Get.put<ThemeController>(_NavTestThemeController());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: HospitalThemeModePicker(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
      expect(find.byIcon(Icons.contrast_rounded), findsOneWidget);
      expect(find.byIcon(Icons.brightness_auto_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.light_mode_rounded));
      await tester.pump();
      expect(themeCtrl.currentThemeMode, AppThemeMode.light);

      await tester.tap(find.byIcon(Icons.contrast_rounded));
      await tester.pump();
      expect(themeCtrl.currentThemeMode, AppThemeMode.pureDark);
    },
  );

  test('RoleBasedNavigation has no duplicate routes and omits Coding & Fee Books for Patients', () {
    for (final roleId in [
      AppConstants.roleIdAdmin,
      AppConstants.roleIdDoctor,
      AppConstants.roleIdStaff,
      AppConstants.roleIdPatient,
    ]) {
      final routes = RoleBasedNavigation.getNavigationItemsForUser(
        roleId: roleId,
        isOwner: true,
        rolePermissions: const ['*'],
        staffPermissions: const ['*'],
      ).map((e) => e.route).toList();
      expect(
        routes.length,
        routes.toSet().length,
        reason: 'Duplicate drawer route found for roleId=$roleId',
      );
      if (roleId == AppConstants.roleIdPatient) {
        expect(routes, isNot(contains(AppConstants.codingFeeBooksRoute)));
      }
    }
  });
}
