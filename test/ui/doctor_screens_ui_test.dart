import 'dart:async' show unawaited;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/doctors/doctor_appointments_screen.dart';
import 'package:witte_dental_pms/features/doctors/doctor_dashboard.dart';
import 'package:witte_dental_pms/features/doctors/doctor_earnings_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

class _StubDoctorAuthRepo extends AuthRepository {
  _StubDoctorAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubDoctorAuthController extends AuthController {
  _StubDoctorAuthController() : super(_StubDoctorAuthRepo());

  final User _user = User.fromJson({
    'id': 31,
    'first_name': 'Priya',
    'surname': 'Nair',
    'email': 'priya.nair@wittedental.test',
    'role_id': AppConstants.roleIdDoctor,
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
  bool get isDoctor => true;

  @override
  Map<String, dynamic>? get currentHospital => _mockHospital.value;

  @override
  bool hasModuleAccess(String module) => module != 'timeline';

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubDoctorThemeController extends ThemeController {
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

class _StubDoctorApiServices extends ApiServices {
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
            'today_appointments': 2,
            'total_patients': 84,
          },
        },
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'data': []},
    );
  }

  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.doctorAppointments) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 501,
              'appointment_id': 'APT-501',
              'patient_id': 88,
              'patient_first_name': 'Aarav',
              'patient_surname': 'Kumar',
              'appointment_time': '10:30 AM',
              'appointment_date': '2026-12-18',
              'treatment_plan': 'Zirconia Crown Prep • Tooth #16',
              'appointment_status': 'Scheduled',
              'global_patient_id': 'UHID-2026-088',
            },
            {
              'id': 502,
              'appointment_id': 'APT-502',
              'patient_id': 89,
              'patient_first_name': 'Meera',
              'patient_surname': 'Menon',
              'appointment_time': '09:15 AM',
              'appointment_date': '2026-12-18',
              'treatment_plan': 'Root Canal Obturation • Tooth #36',
              'appointment_status': 'Completed',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.doctorEarning) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'total_earning': 4850,
            'doctor_earning': [
              {
                'treatment_procedure': 'Endodontics',
                'treatment_method': 'Rotary Root Canal',
                'method_price': 6500,
                'doctor_price': 3250,
                'patient_name': 'Meera Menon',
                'appointment_date': '2026-12-18',
                'appointment_time': '09:15 AM',
              },
              {
                'treatment_procedure': 'Prosthodontics',
                'treatment_method': 'Crown Impression',
                'method_price': 3200,
                'doctor_price': 1600,
                'patient_name': 'Aarav Kumar',
                'appointment_date': '2026-12-17',
                'appointment_time': '11:00 AM',
              },
            ],
          },
        },
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': true, 'data': []},
    );
  }
}

Future<void> _pumpDoctorWidget(
  WidgetTester tester, {
  required Widget screen,
  required ThemeData theme,
  bool pushed = false,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final themeCtrl = _StubDoctorThemeController();
  if (theme == AppTheme.pureDarkTheme) {
    themeCtrl.setThemeMode(AppThemeMode.pureDark);
  } else if (theme == AppTheme.darkTheme) {
    themeCtrl.setThemeMode(AppThemeMode.dark);
  }

  Get
    ..put<ThemeController>(themeCtrl)
    ..put<ApiServices>(_StubDoctorApiServices())
    ..put<AuthController>(_StubDoctorAuthController());

  await tester.pumpWidget(
    GetMaterialApp(
      theme: theme,
      home: pushed ? const Scaffold(body: SizedBox.shrink()) : screen,
    ),
  );
  if (pushed) {
    unawaited(Get.to<void>(() => screen));
  }
  await tester.pumpAndSettle();
}

void main() {
  tearDown(Get.reset);

  testWidgets(
    'DoctorDashboard renders hero, clinical metrics, next consultation, shortcuts, and switches to Schedule & Earnings across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await _pumpDoctorWidget(
          tester,
          screen: const DoctorDashboard(),
          theme: theme,
        );

        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.byTooltip('Ask AI'), findsOneWidget);
        expect(
          tester
              .widget<FloatingActionButton>(find.byType(FloatingActionButton))
              .shape,
          const CircleBorder(),
        );
        expect(find.text('Ask AI'), findsNothing);
        expect(find.text('CLINICAL PRACTICE'), findsOneWidget);
        expect(find.text("Today's Schedule"), findsOneWidget);
        expect(find.text('Chair Queue'), findsWidgets);
        expect(find.text("Today's Visits"), findsOneWidget);
        expect(find.text('Total Patients'), findsOneWidget);
        expect(find.text('Pending / Chair'), findsOneWidget);
        expect(find.text('Completed Today'), findsOneWidget);
        expect(find.text('Next Consultation'), findsOneWidget);
        expect(find.text('Aarav Kumar'), findsOneWidget);
        expect(find.text('Clinical Shortcuts'), findsOneWidget);

        // Switch to Schedule tab
        await tester.tap(find.text('Schedule').last);
        await tester.pumpAndSettle();
        expect(find.text('Doctor Appointments'), findsOneWidget);
        expect(find.text('Consultation Queue'), findsOneWidget);

        // Switch to Earnings tab
        await tester.tap(find.text('Earnings').last);
        await tester.pumpAndSettle();
        expect(find.text('My Earnings'), findsOneWidget);
        expect(find.text('TOTAL DOCTOR EARNINGS'), findsOneWidget);
        expect(find.text('₹4850'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'DoctorAppointmentsScreen filters status, displays time-badge cards, and opens visit detail sheet when pushed',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const DoctorAppointmentsScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.byType(AppBarBackButton), findsOneWidget);
      expect(find.byTooltip('Notifications'), findsNothing);
      expect(find.byTooltip('Previous Day'), findsOneWidget);
      expect(find.byTooltip('Next Day'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Menon'), findsOneWidget);

      await tester.ensureVisible(find.text('Completed (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completed (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Meera Menon'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsNothing);

      await tester.ensureVisible(find.text('All (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      expect(find.text('Tooth Chart & Plan'), findsOneWidget);
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('Mark Completed'), findsOneWidget);
    },
  );

  testWidgets(
    'DoctorEarningsScreen filters payout ledger and opens earning detail sheet across Pure Dark theme',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const DoctorEarningsScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.byType(AppBarBackButton), findsOneWidget);
      expect(find.byTooltip('View Payslip PDF'), findsOneWidget);
      expect(find.text('TOTAL DOCTOR EARNINGS'), findsOneWidget);
      expect(find.text('₹4850'), findsOneWidget);
      expect(find.text('Cases Settled'), findsOneWidget);
      expect(find.text('Avg Share'), findsOneWidget);
      expect(find.text('Rotary Root Canal'), findsOneWidget);
      expect(find.text('Crown Impression'), findsOneWidget);

      await tester.tap(find.text('Rotary Root Canal'));
      await tester.pumpAndSettle();
      expect(find.text('Patient: Meera Menon'), findsOneWidget);
      expect(find.text('Method: ₹6500 • Share: ₹3250'), findsOneWidget);
    },
  );
}
