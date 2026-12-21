import 'dart:async' show unawaited;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/app/routes/app_pages.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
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
import 'package:witte_dental_pms/features/notifications/presentation/pages/notifications_screen.dart';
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
  _NavTestAuthController(
    this._admin, {
    this.patient = false,
    this.doctor = false,
    this.staff = false,
    this.superAdmin = false,
  }) : super(_NavTestAuthRepo());

  final bool _admin;
  final bool patient;
  final bool doctor;
  final bool staff;
  final bool superAdmin;
  late final User _user = User.fromJson({
    'id': 1,
    'first_name': 'Dr. Karthik',
    'surname': 'Rao',
    'email': 'admin@wittedental.test',
    'role_id': superAdmin
        ? AppConstants.roleIdSuperAdmin
        : patient
        ? AppConstants.roleIdPatient
        : doctor
        ? AppConstants.roleIdDoctor
        : staff
        ? AppConstants.roleIdStaff
        : AppConstants.roleIdAdmin,
    'hospital_id': 1,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  @override
  User? get currentUser => _user;

  @override
  bool get isAdmin => _admin;

  @override
  bool get isSuperAdmin => superAdmin;

  @override
  bool get isDoctor => doctor;

  @override
  bool get isStaff => staff;

  @override
  bool get isPatient => patient;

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
        expect(
          find.descendant(
            of: find.byType(AppLogoDrawerButton),
            matching: find.byType(Image),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(AppLogoDrawerButton),
            matching: find.byType(CustomPaint),
          ),
          findsOneWidget,
        );
        expect(find.byTooltip('Switch theme'), findsOneWidget);
        expect(find.byType(AppBarActionButton), findsOneWidget);

        await tester.tap(find.byType(AppLogoDrawerButton));
        await tester.pump();
        expect(drawerOpened, isTrue);
      }
    },
  );

  testWidgets(
    'RoleBasedDrawer renders Skool deck curved header, identity card, close trigger, and footer actions for Admin',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(true));

      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await tester.pumpWidget(
          GetMaterialApp(
            theme: theme,
            home: const Scaffold(body: RoleBasedDrawer()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Witte Dental'), findsOneWidget);
        expect(find.text('Clinical Workspace'), findsOneWidget);
        expect(find.text('Dr. Karthik Rao'), findsOneWidget);
        expect(find.text('Administrator'), findsOneWidget);
        expect(find.text('Clinic pulse, KPIs & quick launch'), findsOneWidget);
        expect(find.byType(ClipPath), findsWidgets);
        expect(find.byTooltip('Close menu'), findsOneWidget);
        expect(find.byIcon(Icons.tune_rounded), findsNothing);
        expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
        expect(find.text('AI Clinical Co-Pilot'), findsNothing);
        expect(find.text('Patients'), findsNothing);
        expect(find.text('Accounts & Billing'), findsNothing);
        expect(find.text('Business Profile'), findsNothing);
      }
    },
  );

  testWidgets(
    'RoleBasedDrawer renders unified 2-line cards, role badge, and sections for Super Admin and Staff',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(false, superAdmin: true));
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const Scaffold(body: RoleBasedDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Super Admin'), findsOneWidget);
      expect(find.text('SaaS Dashboard'), findsOneWidget);
      expect(
        find.text('Platform clinics, tenants & plans'),
        findsOneWidget,
      );
      expect(find.text('GOVERNANCE & ACCOUNT'), findsOneWidget);
      expect(find.byIcon(Icons.tune_rounded), findsNothing);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get
        ..reset()
        ..put<AuthController>(_NavTestAuthController(false, staff: true));
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: RoleBasedDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Staff Member'), findsOneWidget);
      expect(find.text('Front-desk metrics & quick tools'), findsOneWidget);
      expect(find.text('Profile & Password'), findsNothing);
      expect(find.byIcon(Icons.tune_rounded), findsNothing);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'RoleBasedDrawer renders Patient Skool deck without Settings, Profile & Security, AI Care Assistant, or filter chips',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(false, patient: true));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const Scaffold(body: RoleBasedDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      // Patient footer hides Settings and omits Profile & Security / AI Care Assistant / filter chips.
      expect(find.byIcon(Icons.tune_rounded), findsNothing);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
      expect(find.text('AI Care Assistant'), findsNothing);
      expect(find.text('Book Appointment'), findsNothing);
      expect(find.text('Profile & Security'), findsNothing);
      expect(find.text('ACCOUNT & SECURITY'), findsNothing);
      expect(find.text('All (12)'), findsNothing);
      expect(find.text('RECORDS & DIAGNOSTICS'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('My Payments'),
        150,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      expect(find.text('FAMILY & BENEFITS'), findsOneWidget);
      expect(find.text('My Payments'), findsOneWidget);
    },
  );

  testWidgets(
    'RoleBasedDrawer omits Settings footer button in Doctor flow while keeping Sign Out',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(false, doctor: true));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const Scaffold(body: RoleBasedDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.tune_rounded), findsNothing);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
      expect(find.text('Doctor'), findsOneWidget);
      expect(find.text('Today schedule, stats & chairside'), findsOneWidget);
      expect(find.text('Profile & Password'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('My Earnings'),
        200,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      expect(find.text('My Earnings'), findsOneWidget);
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

  testWidgets(
    'AppLogoDrawerButton.auto shows Back button on pushed non-navbar Patient screens and pops back',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(false, patient: true));

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppConstants.patientDashboard,
          getPages: [
            GetPage(
              name: AppConstants.patientDashboard,
              page: () => Builder(
                builder: (context) => Scaffold(
                  drawer: RoleBasedDrawer.forScreen(context),
                  appBar: AppBar(
                    leadingWidth: AppLogoDrawerButton.barLeadingWidth,
                    titleSpacing: AppLogoDrawerButton.barTitleSpacing,
                    leading: AppLogoDrawerButton.auto(context),
                    title: const Text('Patient Home'),
                  ),
                ),
              ),
            ),
            GetPage(
              name: AppConstants.patientEnquiryRoute,
              page: () => Builder(
                builder: (context) => Scaffold(
                  drawer: RoleBasedDrawer.forScreen(context),
                  appBar: AppBar(
                    leadingWidth: AppLogoDrawerButton.barLeadingWidth,
                    titleSpacing: AppLogoDrawerButton.barTitleSpacing,
                    leading: AppLogoDrawerButton.auto(context),
                    title: const Text('Clinic Enquiry'),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Root navbar route keeps the drawer button and Scaffold drawer.
      expect(find.byType(AppLogoDrawerButton), findsOneWidget);
      expect(find.byType(AppBarBackButton), findsNothing);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).drawer,
        isNotNull,
      );

      // Pushing a non-navbar patient screen switches to AppBarBackButton.
      unawaited(Get.toNamed(AppConstants.patientEnquiryRoute));
      await tester.pumpAndSettle();

      expect(find.text('Clinic Enquiry'), findsOneWidget);
      expect(find.byType(AppBarBackButton), findsOneWidget);
      expect(find.byType(AppLogoDrawerButton), findsNothing);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).drawer,
        isNull,
      );

      // Tapping Back pops to the root navbar screen.
      await tester.tap(find.byType(AppBarBackButton));
      await tester.pumpAndSettle();

      expect(find.text('Patient Home'), findsOneWidget);
      expect(find.byType(AppLogoDrawerButton), findsOneWidget);
    },
  );

  testWidgets(
    'Admin navbar routes keep drawer button while non-navbar pushed routes show Back button',
    (tester) async {
      Get.put<AuthController>(_NavTestAuthController(true));

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppConstants.adminHomeScreen,
          getPages: [
            GetPage(
              name: AppConstants.adminHomeScreen,
              page: () => Builder(
                builder: (context) => Scaffold(
                  appBar: AppBar(
                    leading: AppLogoDrawerButton.auto(context),
                    title: const Text('Admin Home'),
                  ),
                ),
              ),
            ),
            GetPage(
              name: AppConstants.appointmentScreen,
              page: () => Builder(
                builder: (context) => Scaffold(
                  appBar: AppBar(
                    leading: AppLogoDrawerButton.auto(context),
                    title: const Text('Appointments'),
                  ),
                ),
              ),
            ),
            GetPage(
              name: AppConstants.profileSecurityRoute,
              page: () => Builder(
                builder: (context) => Scaffold(
                  appBar: AppBar(
                    leading: AppLogoDrawerButton.auto(context),
                    title: const Text('Profile & Security'),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Navbar route pushed from Admin Home keeps the drawer button.
      unawaited(Get.toNamed(AppConstants.appointmentScreen));
      await tester.pumpAndSettle();
      expect(find.byType(AppLogoDrawerButton), findsOneWidget);
      expect(find.byType(AppBarBackButton), findsNothing);

      // Non-navbar route pushed from Admin shows AppBarBackButton.
      unawaited(Get.toNamed(AppConstants.profileSecurityRoute));
      await tester.pumpAndSettle();
      expect(find.byType(AppBarBackButton), findsOneWidget);
      expect(find.byType(AppLogoDrawerButton), findsNothing);
    },
  );

  testWidgets(
    'AppBarNotificationButton opens NotificationsScreen without AppBar Refresh icon',
    (tester) async {
      Get
        ..put<AuthController>(_NavTestAuthController(false, patient: true))
        ..put<ApiServices>(_StubNavApiServices());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          initialRoute: AppConstants.patientDashboard,
          getPages: [
            GetPage(
              name: AppConstants.patientDashboard,
              page: () => Builder(
                builder: (context) => const Scaffold(
                  appBar: ThemeAwareAppBar(
                    title: 'Patient Home',
                    showDrawerLogo: true,
                    actions: [
                      AppBarNotificationButton(),
                      SizedBox(width: 12),
                    ],
                  ),
                ),
              ),
            ),
            GetPage(
              name: AppConstants.notificationsRoute,
              page: () => const NotificationsScreen(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('appbar_notification_badge')),
        findsOneWidget,
      );
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.byType(AppBarBackButton), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsNothing);
      expect(find.text('Appointment Confirmed'), findsOneWidget);
      expect(find.text('Unread (1)'), findsOneWidget);

      // Tapping notification still opens detail and marks read locally even if backend returns 500
      await tester.tap(find.text('Appointment Confirmed'));
      await tester.pumpAndSettle();
      expect(
        find.text('Root Canal Review scheduled for 22 Dec.'),
        findsWidgets,
      );
      Navigator.pop(Get.context!);
      await tester.pumpAndSettle();
      expect(find.text('Unread (0)'), findsOneWidget);

      // Returning to Patient Home hides the AppBar unread badge.
      Navigator.pop(Get.context!);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('appbar_notification_badge')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'NotificationsScreen renders enhanced UI and Mark all read across themes',
    (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.pureDarkTheme]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        Get
          ..reset()
          ..put<AuthController>(_NavTestAuthController(false, patient: true))
          ..put<ApiServices>(_StubMultiNotificationsApiServices());

        await tester.pumpWidget(
          GetMaterialApp(
            key: ValueKey(theme.brightness),
            theme: theme,
            initialRoute: AppConstants.patientDashboard,
            getPages: [
              GetPage(
                name: AppConstants.patientDashboard,
                page: () => Builder(
                  builder: (context) => const Scaffold(
                    appBar: ThemeAwareAppBar(
                      title: 'Patient Home',
                      showDrawerLogo: true,
                      actions: [
                        AppBarNotificationButton(),
                        SizedBox(width: 12),
                      ],
                    ),
                  ),
                ),
              ),
              GetPage(
                name: AppConstants.notificationsRoute,
                page: () => const NotificationsScreen(),
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2'), findsOneWidget);
        await tester.tap(find.byTooltip('Notifications'));
        await tester.pumpAndSettle();

        expect(find.text('2 unread of 2 alerts'), findsOneWidget);
        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('Unread (2)'), findsOneWidget);
        expect(find.text('Read (0)'), findsOneWidget);
        expect(find.byTooltip('Mark all as read'), findsOneWidget);
        expect(find.text('Mark all read'), findsOneWidget);

        await tester.tap(find.text('Mark all read'));
        await tester.pumpAndSettle();

        expect(find.text('All 2 alerts read'), findsOneWidget);
        expect(find.text('Unread (0)'), findsOneWidget);
        expect(find.text('Read (2)'), findsOneWidget);
        expect(find.byTooltip('Mark all as read'), findsNothing);
        expect(find.text('Mark all read'), findsNothing);

        await tester.tap(find.text('Read (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Invoice Paid'), findsOneWidget);

        Navigator.pop(Get.context!);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('appbar_notification_badge')),
          findsNothing,
        );
      }
    },
  );
}

class _StubMultiNotificationsApiServices extends ApiServices {
  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.getNotifications) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'notifications': [
            {
              'id': 10,
              'type': 'appointment_reminder',
              'title': 'Appointment Confirmed',
              'message': 'Root Canal Review scheduled for 22 Dec.',
              'created_at': '2026-12-21 09:30:00',
              'is_read': false,
            },
            {
              'id': 11,
              'type': 'payment_receipt',
              'title': 'Invoice Paid',
              'message': 'Receipt #INV-402 is ready to download.',
              'created_at': '2026-12-20 14:15:00',
              'is_read': false,
            },
          ],
        },
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': true},
    );
  }
}

class _StubNavApiServices extends ApiServices {
  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.getNotifications) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'notifications': [
            {
              'id': 1,
              'title': 'Appointment Confirmed',
              'message': 'Root Canal Review scheduled for 22 Dec.',
              'created_at': '2026-12-18 10:00:00',
              'is_read': false,
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.changeNotificationStatus) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 500,
        statusMessage: 'Internal Server Error',
        data: {'status': false, 'message': 'Internal Server Error'},
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': true},
    );
  }
}
