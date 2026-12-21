import 'dart:async' show unawaited;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/services/security_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/payroll/payslip_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/coding_fee_books_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/supply_chain_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/staff/data/models/staff_model.dart';
import 'package:witte_dental_pms/features/staff/presentation/pages/staff_dashboard_screen.dart';
import 'package:witte_dental_pms/features/staff/presentation/screens/staff_details_screen.dart';

class _StubStaffAuthRepo extends AuthRepository {
  _StubStaffAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubStaffAuthController extends AuthController {
  _StubStaffAuthController({this.enableTimeline = false})
    : super(_StubStaffAuthRepo());

  final bool enableTimeline;

  final User _user = User.fromJson({
    'id': 51,
    'first_name': 'Arjun',
    'surname': 'Rao',
    'email': 'arjun.rao@wittedental.test',
    'role_id': AppConstants.roleIdStaff,
    'hospital_id': 1,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  final Rx<Map<String, dynamic>?> _mockHospital = Rx<Map<String, dynamic>?>(
    const {'id': 1, 'name': 'Witte Main Clinic'},
  );

  @override
  User? get currentUser => _user;

  @override
  bool get isStaff => true;

  @override
  String get staffCategoryName => 'Front Desk Coordinator';

  @override
  Map<String, dynamic>? get currentHospital => _mockHospital.value;

  @override
  bool hasModuleAccess(String module) =>
      enableTimeline || module != 'timeline';

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubStaffThemeController extends ThemeController {
  final Rx<AppThemeMode> _mode = AppThemeMode.light.obs;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  AppThemeMode get currentThemeMode => _mode.value;

  @override
  bool get isPureDark => _mode.value == AppThemeMode.pureDark;

  @override
  void setThemeMode(AppThemeMode mode) {
    _mode.value = mode;
  }
}

class _StubStaffSecurityService extends SecurityService {
  final RxBool _bio = false.obs;
  final RxBool _screen = true.obs;
  final RxInt _idle = 15.obs;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  void onClose() {}

  @override
  bool get biometricEnabled => _bio.value;

  @override
  String get biometricLabel => 'Fingerprint or Face ID';

  @override
  bool get screenshotRestricted => _screen.value;

  @override
  int get idleTimeoutMinutes => _idle.value;

  @override
  Future<void> refreshBiometricCapabilities() async {}

  @override
  Future<bool> setBiometricEnabled(bool enabled) async {
    _bio.value = enabled;
    return enabled;
  }

  @override
  Future<void> setScreenshotRestricted(bool restricted) async {
    _screen.value = restricted;
  }

  @override
  Future<void> setIdleTimeoutMinutes(int minutes) async {
    _idle.value = minutes;
  }
}

class _StubStaffApiServices extends ApiServices {
  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.roleBasedDashboard) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'dashboard_stats': {
            'today_appointments': 14,
            'pending_inquiries': 5,
            'total_patients': 240,
            'lab_cases': 3,
          },
        },
      );
    }
    if (path == ApiEndpoints.getAppointmentList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 801,
              'appointment_id': 'APT-801',
              'patient_first_name': 'Sneha',
              'patient_surname': 'Iyer',
              'appointment_date': '2026-12-21',
              'appointment_time': '11:00 AM',
              'treatment_plan': 'Scaling & Polishing',
              'appointment_status': 'Scheduled',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.clinicalOpsLabCases) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 401,
              'patientName': 'Aarav Kumar',
              'caseType': 'Zirconia Crown',
              'labName': 'Precision Dental Lab',
              'status': 'In Progress',
              'createdAt': '2026-12-21T09:00:00',
            },
          ],
        },
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'data': []},
    );
  }
}

Future<void> _pumpStaffDashboard(
  WidgetTester tester, {
  required ThemeData theme,
  bool enableTimeline = false,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final themeCtrl = _StubStaffThemeController();
  if (theme == AppTheme.pureDarkTheme) {
    themeCtrl.setThemeMode(AppThemeMode.pureDark);
  } else if (theme == AppTheme.darkTheme) {
    themeCtrl.setThemeMode(AppThemeMode.dark);
  }

  Get
    ..put<ThemeController>(themeCtrl)
    ..put<ApiServices>(_StubStaffApiServices())
    ..put<SecurityService>(_StubStaffSecurityService())
    ..put<AuthController>(
      _StubStaffAuthController(enableTimeline: enableTimeline),
    );

  await tester.pumpWidget(
    GetMaterialApp(theme: theme, home: const StaffDashboardScreen()),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }
}

void main() {
  tearDown(Get.reset);

  testWidgets(
    'StaffDashboardScreen renders modern hero, metrics grid, shortcuts, and scanner dock across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await _pumpStaffDashboard(tester, theme: theme);

        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.byTooltip('Ask AI'), findsOneWidget);
        expect(
          tester
              .widget<FloatingActionButton>(find.byType(FloatingActionButton))
              .shape,
          const CircleBorder(),
        );
        expect(find.text('Staff Workspace'), findsOneWidget);
        expect(find.text('Witte Main Clinic'), findsWidgets);
        expect(find.text('FRONT DESK COORDINATOR'), findsOneWidget);
        expect(find.text('Welcome, Arjun Rao'), findsOneWidget);
        expect(find.text('Chair Queue'), findsWidgets);
        expect(find.text('Inquiries'), findsWidgets);
        expect(find.text('Department Overview'), findsOneWidget);
        expect(find.text('Today Appointments'), findsOneWidget);
        expect(find.text('Pending Inquiries'), findsOneWidget);
        expect(find.text('14'), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
        expect(find.text('Workspace Shortcuts'), findsOneWidget);
        expect(find.text('Shift Clock'), findsOneWidget);
        expect(find.text('Waitlist'), findsOneWidget);
        expect(find.text('Tele-Care'), findsOneWidget);
        expect(find.text('Witte Scanner'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);

        // Switching to the last navbar tab renders Profile & Security.
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Profile & Security'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'Staff role expanded shortcuts and screens (PayslipScreen, StaffDetailsScreen, SupplyChainScreen, CodingFeeBooksScreen) render in Pure Dark',
    (tester) async {
      await _pumpStaffDashboard(tester, theme: AppTheme.pureDarkTheme);

      final shortcutsList = find.descendant(
        of: find.byType(SizedBox),
        matching: find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.horizontal,
        ),
      );
      expect(tester.widget<ListView>(shortcutsList).semanticChildCount, 6);
      await tester.dragUntilVisible(
        find.text('Supply FEFO'),
        shortcutsList,
        const Offset(-250, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Supply FEFO'), findsOneWidget);
      expect(find.text('AI Co-Pilot'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      // PayslipScreen
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final themeCtrl = _StubStaffThemeController()
        ..setThemeMode(AppThemeMode.pureDark);
      Get
        ..put<ThemeController>(themeCtrl)
        ..put<ApiServices>(_StubStaffApiServices())
        ..put<AuthController>(_StubStaffAuthController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const PayslipScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Salary Payslip'), findsOneWidget);
      expect(find.text('Monthly salary & PDF statement'), findsOneWidget);

      // SupplyChainScreen & CodingFeeBooksScreen
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const SupplyChainScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Supply Chain & FEFO'), findsOneWidget);
      expect(find.text('Batch expiry alerts & branch transfers'), findsOneWidget);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const CodingFeeBooksScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Coding & Fee Books'), findsOneWidget);
      expect(
        find.text('CDT, ICD-10 & procedure fee schedules'),
        findsOneWidget,
      );

      // StaffDetailsScreen via route args
      final staff = Staff.fromJson({
        'id': 51,
        'staff_category': 'Front Desk Coordinator',
        'staff_category_id': 2,
        'qualification': 'MBA Healthcare',
        'role_id': AppConstants.roleIdStaff,
        'role_name': 'Staff',
        'first_name': 'Arjun',
        'surname': 'Rao',
        'email': 'arjun.rao@wittedental.test',
        'phone': '+91 9876543210',
        'dob': '1995-04-12',
        'age': 31,
        'gender': 'Male',
        'image': '',
        'address': '12 MG Road, Bengaluru',
        'status': 1,
        'created_at': '2026-01-15 09:00:00',
        'updated_at': '2026-01-15 09:00:00',
      });
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: Builder(
            builder: (_) => const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        Get.to<void>(() => const StaffDetailsScreen(), arguments: staff),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arjun Rao'), findsWidgets);
      expect(find.text('Front Desk Coordinator'), findsWidgets);
      expect(find.text('MBA Healthcare'), findsOneWidget);
    },
  );

  testWidgets(
    'StaffDashboardScreen renders Clinic Operations Timeline with Ops & Audit filter in Pure Dark',
    (tester) async {
      await _pumpStaffDashboard(
        tester,
        theme: AppTheme.pureDarkTheme,
        enableTimeline: true,
        settle: false,
      );

      final timelineTitle = find.text('Clinic Operations Timeline');
      await tester.dragUntilVisible(
        timelineTitle,
        find.byType(ListView).first,
        const Offset(0, -300),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(timelineTitle, findsOneWidget);
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Ops & Audit (1)'), findsOneWidget);
      expect(find.text('Sneha Iyer'), findsOneWidget);
    },
  );
}
