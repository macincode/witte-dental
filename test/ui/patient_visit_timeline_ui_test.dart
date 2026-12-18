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
import 'package:witte_dental_pms/features/patients/patient_dashboard.dart';
import 'package:witte_dental_pms/features/patients/patient_visit_timeline_screen.dart';

class _StubTimelineAuthRepo extends AuthRepository {
  _StubTimelineAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubTimelineAuthController extends AuthController {
  _StubTimelineAuthController() : super(_StubTimelineAuthRepo());

  final User _user = User.fromJson({
    'id': 10,
    'first_name': 'Aarav',
    'surname': 'Kumar',
    'email': 'aarav@wittedental.test',
    'phone': '9876543210',
    'role_id': AppConstants.roleIdPatient,
    'hospital_id': 1,
    'global_patient_id': 'UHID-2026-001',
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  final Rx<Map<String, dynamic>?> _selected = Rx<Map<String, dynamic>?>(const {
    'id': 10,
    'first_name': 'Aarav',
    'surname': 'Kumar',
    'global_patient_id': 'UHID-2026-001',
  });

  final RxList<Map<String, dynamic>> _members = <Map<String, dynamic>>[
    {
      'id': 10,
      'first_name': 'Aarav',
      'surname': 'Kumar',
      'global_patient_id': 'UHID-2026-001',
    },
  ].obs;

  @override
  User? get currentUser => _user;

  @override
  bool get isPatient => true;

  @override
  Map<String, dynamic>? get selectedMember => _selected.value;

  @override
  List<Map<String, dynamic>> get patientMembers => _members;

  final Rx<Map<String, dynamic>?> _hospital = Rx<Map<String, dynamic>?>(
    const {'id': 1, 'name': 'Witte Main Clinic'},
  );

  @override
  Map<String, dynamic>? get currentHospital => _hospital.value;

  @override
  bool hasModuleAccess(String module) => true;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubTimelineThemeController extends ThemeController {
  _StubTimelineThemeController({required AppThemeMode mode}) : _mode = mode.obs;

  final Rx<AppThemeMode> _mode;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  AppThemeMode get currentThemeMode => _mode.value;

  @override
  bool get isPureDark => _mode.value == AppThemeMode.pureDark;
}

class _StubTimelineApiServices extends ApiServices {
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
          'dashboard_stats': {'upcoming_count': 1},
        },
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': true, 'data': []},
    );
  }

  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    if (path == ApiEndpoints.patientAppointment ||
        path == ApiEndpoints.patientAppointmentList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 102,
              'apt_id': 'APT-102',
              'treatment_name': 'Root Canal Obturation',
              'doctor_name': 'Dr. Priya Nair',
              'appointment_date': '2026-12-22 10:30:00',
              'appointment_time': '10:30 AM',
              'appointment_status': 'Scheduled',
              'tooth_no': '16',
              'treatment_method': 'Rotary Endodontics',
              'hospital_name': 'Witte Main Clinic',
              'total': 4500,
              'summaries': [
                {
                  'treatment_stage': 'Step 2',
                  'summary': '<p>Master cone radiograph verified cleanly.</p>',
                },
              ],
            },
            {
              'id': 101,
              'apt_id': 'APT-101',
              'treatment_name': 'Routine Oral Prophylaxis',
              'doctor_name': 'Dr. Karthik Rao',
              'appointment_date': '2026-11-18 04:00:00',
              'appointment_time': '04:00 PM',
              'appointment_status': 'Completed',
              'tooth_no': 'Full Mouth',
              'treatment_method': 'Ultrasonic Scaling',
              'hospital_name': 'Witte Anna Nagar',
              'total': 1500,
              'summaries': [
                {
                  'treatment_stage': 'Completed',
                  'summary': 'Minimal calculus removed; oral hygiene good.',
                },
              ],
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.patientPrescriptionListMapping) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'date': '2026-12-22',
              'prescription': [
                {
                  'appointment_id': 102,
                  'medicine_name': 'Ketorolac DT',
                  'dosage': '1 tab SOS',
                  'quantity': 6,
                },
              ],
            },
          ],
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

void main() {
  tearDown(Get.reset);

  Future<void> pumpWidgetScreen(
    WidgetTester tester, {
    required Widget widget,
    required ThemeData theme,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get
      ..put<ApiServices>(_StubTimelineApiServices())
      ..put<AuthController>(_StubTimelineAuthController())
      ..put<ThemeController>(
        _StubTimelineThemeController(
          mode: theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor
              ? AppThemeMode.pureDark
              : theme.brightness == Brightness.dark
              ? AppThemeMode.dark
              : AppThemeMode.light,
        ),
      );

    await tester.pumpWidget(GetMaterialApp(theme: theme, home: widget));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets(
    'PatientDashboard renders enhanced Visit Card and embedded Visit Timeline across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpWidgetScreen(
          tester,
          widget: const PatientDashboard(),
          theme: theme,
          size: const Size(360, 780),
        );

        expect(find.text('NEXT APPOINTMENT'), findsOneWidget);
        expect(find.text('Root Canal Obturation'), findsWidgets);
        expect(find.textContaining('Tooth 16'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Visit Timeline'),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Visit Timeline'), findsOneWidget);
        expect(find.text('1 completed • 1 upcoming'), findsOneWidget);
        expect(find.text('Full'), findsOneWidget);
        expect(find.text('Visit #2'), findsOneWidget);
        expect(find.text('Ketorolac DT'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'PatientVisitTimelineScreen supports filtering, card expansion, and structured Visit Detail sheet',
    (tester) async {
      await pumpWidgetScreen(
        tester,
        widget: const PatientVisitTimelineScreen(),
        theme: AppTheme.pureDarkTheme,
      );

      expect(find.text('Visit Timeline'), findsOneWidget);
      expect(find.text("Aarav Kumar's Care Journey"), findsOneWidget);
      expect(find.text('Visit #2'), findsOneWidget);
      expect(find.text('Ketorolac DT'), findsOneWidget);

      await tester.ensureVisible(find.text('Details'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Clinical Visit Notes (1)'), findsOneWidget);
      expect(find.text('Prescribed Medications (1)'), findsOneWidget);
      expect(find.text('Book Follow-up'), findsOneWidget);

      Navigator.of(tester.element(find.text('Book Follow-up'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.scrollUntilVisible(
        find.text('Visit #1'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Visit #1'), findsOneWidget);

      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, 600),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('Completed (1)'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Completed (1)'));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Routine Oral Prophylaxis'), findsOneWidget);
      expect(find.text('Root Canal Obturation'), findsNothing);
    },
  );
}
