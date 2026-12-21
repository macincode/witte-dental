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
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_patient_detail_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_screen.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/patients/clinic_messages_screen.dart';

class _StubAuthRepo extends AuthRepository {
  _StubAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubAuthController extends AuthController {
  _StubAuthController() : super(_StubAuthRepo());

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
  bool get isAdmin => true;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubAppointmentController extends AdminAppointmentController {
  @override
  Future<List<dynamic>> getAppointmentListData({int? doctorId}) async {
    adminAppointmentList.assignAll([
      {
        'id': 10,
        'appointment_id': 'APT-101',
        'patient_id': 50,
        'patient_first_name': 'Aarav',
        'patient_sur_name': 'Kumar',
        'doctor_name': 'Dr. Priya',
        'treatment_name': 'Root Canal Therapy',
        'appointment_date': '2026-12-17',
        'appointment_time': '10:30 AM',
        'appointment_status': 'Open',
        'service_id': 0,
      },
      {
        'id': 11,
        'appointment_id': 'APT-102',
        'patient_id': 51,
        'patient_first_name': 'Meera',
        'patient_sur_name': 'Nair',
        'doctor_name': 'Dr. Arun',
        'treatment_name': 'Ceramic Crown',
        'appointment_date': '2026-12-16',
        'appointment_time': '02:00 PM',
        'appointment_status': 'Completed',
        'service_id': 1,
      },
    ]);
    return adminAppointmentList;
  }

  @override
  Future<bool> updateStatus(int id, String status) async {
    return true;
  }
}

class _StubPatientController extends AdminPatientController {
  @override
  Future<List<dynamic>> getPatientListData({bool? includeShared}) async {
    adminPatientList.assignAll([
      {
        'id': 50,
        'first_name': 'Aarav',
        'surname': 'Kumar',
        'phone': '9876543210',
        'global_patient_id': 'UHID-2026-001',
        'patient_reg_no': 'REG-001',
        'age': 32,
        'gender': 'male',
        'patient_type': 'Walk-in',
        'status': 1,
        'created_at': '2026-12-10 09:00:00',
      },
      {
        'id': 51,
        'first_name': 'Meera',
        'surname': 'Nair',
        'phone': '9876501234',
        'global_patient_id': 'UHID-2026-002',
        'patient_reg_no': 'REG-002',
        'age': 28,
        'gender': 'female',
        'patient_type': 'Referred',
        'status': 0,
        'created_at': '2026-10-01 11:00:00',
      },
    ]);
    return adminPatientList;
  }

  @override
  Future<void> deletePatientData(String patientId) async {
    adminPatientList.removeWhere((p) => p['id'].toString() == patientId);
  }
}

class _StubUiThemeController extends ThemeController {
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

class _StubPatientFlowApiServices extends ApiServices {
  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.getMedicalRecords) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'data': [
            {
              'patient_id': 50,
              'med_ran_id': 'MED-2026-01',
              'astjma': '1',
              'penicilin': 'Yes',
              'medication': 'Salbutamol inhaler',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.getAppointmentList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'data': [
            {
              'id': 10,
              'appointment_id': 'APT-101',
              'patient_id': 50,
              'doctor_name': 'Dr. Priya Nair',
              'treatment_name': 'Root Canal Therapy',
              'appointment_date': '2026-12-18',
              'appointment_time': '10:30 AM',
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
          'data': [
            {
              'id': 201,
              'patientId': 50,
              'caseCode': 'LC-201',
              'caseType': 'Zirconia Crown',
              'labName': 'Precision Dental Lab',
              'stage': 'In Fabrication',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.messageThreads) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'data': [
            {'patient_id': 50, 'patient_name': 'Aarav Kumar'},
            {'patient_id': 51, 'patient_name': 'Meera Nair'},
          ],
        },
      );
    }
    if (path.contains('/50')) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'data': [
            {
              'sender_type': 'patient',
              'sender_name': 'Aarav Kumar',
              'channel': 'in_app',
              'body': 'Is my crown ready for fitting?',
            },
            {
              'sender_type': 'doctor',
              'sender_name': 'Dr. Karthik Rao',
              'channel': 'in_app',
              'body': 'Yes, scheduled for tomorrow morning.',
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

  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'data': []},
    );
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> pumpScreen(
    WidgetTester tester, {
    required Widget screen,
    required Size size,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final themeCtrl = _StubUiThemeController();
    if (theme == AppTheme.pureDarkTheme) {
      themeCtrl.setThemeMode(AppThemeMode.pureDark);
    } else if (theme == AppTheme.darkTheme) {
      themeCtrl.setThemeMode(AppThemeMode.dark);
    }

    Get
      ..put<ThemeController>(themeCtrl)
      ..put<ApiServices>(_StubPatientFlowApiServices())
      ..put<AuthController>(_StubAuthController())
      ..put<AdminAppointmentController>(_StubAppointmentController())
      ..put<AdminPatientController>(_StubPatientController());

    await tester.pumpWidget(GetMaterialApp(theme: theme, home: screen));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'AppointmentScreen renders across light, dark, and pure dark themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const AppointmentScreen(),
          size: const Size(360, 640),
          theme: theme,
        );

        expect(find.text('Appointments'), findsOneWidget);
        expect(find.text('Appointments Management'), findsOneWidget);
        expect(find.text('Recent Appointments'), findsOneWidget);
        expect(find.text('Aarav Kumar'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'AppointmentlistManagement filters by status chip and search query',
    (tester) async {
      await pumpScreen(
        tester,
        screen: const AppointmentlistManagement(),
        size: const Size(390, 844),
        theme: AppTheme.lightTheme,
      );

      expect(find.text('Appointments List'), findsOneWidget);
      expect(find.text('2 appointments'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Nair'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));

      await tester.tap(find.widgetWithText(ChoiceChip, 'Open'));
      await tester.pumpAndSettle();
      expect(find.text('1 appointment'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Nair'), findsNothing);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('2 appointments'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Root Canal');
      await tester.pumpAndSettle();
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Nair'), findsNothing);
    },
  );

  testWidgets(
    'AdminAppointmentController does not throw markNeedsBuild during build when mounted inside Obx Builder',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Get
        ..put<ThemeController>(_StubUiThemeController())
        ..put<ApiServices>(_StubPatientFlowApiServices())
        ..put<AuthController>(_StubAuthController())
        ..put<AdminAppointmentController>(AdminAppointmentController());

      final ctrl = Get.find<AdminAppointmentController>();

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: Obx(
            () => Stack(
              children: [
                if (ctrl.isLoading.value) const SizedBox.shrink(),
                Builder(builder: (_) => const AppointmentlistManagement()),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Appointments List'), findsOneWidget);
    },
  );

  testWidgets(
    'PatientScreen renders across light, dark, and pure dark themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const PatientScreen(),
          size: const Size(760, 800),
          theme: theme,
        );

        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Patients'),
          ),
          findsOneWidget,
        );
        expect(find.text('Patient Management'), findsOneWidget);
        expect(find.text('Recent Patients'), findsOneWidget);
        expect(find.text('Aarav Kumar'), findsOneWidget);
        expect(find.text('UHID-2026-001'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'PatientlistManagement renders cards, search, and demographic filters cleanly',
    (tester) async {
      await pumpScreen(
        tester,
        screen: const PatientlistManagement(),
        size: const Size(360, 640),
        theme: AppTheme.pureDarkTheme,
      );

      expect(find.text('Patient List'), findsOneWidget);
      expect(find.text('2 patients'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Nair'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));

      await tester.enterText(find.byType(TextField).first, 'Meera');
      await tester.pumpAndSettle();
      expect(find.text('1 patient'), findsOneWidget);
      expect(find.text('Meera Nair'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsNothing);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('2 patients'), findsOneWidget);

      await tester.tap(find.byTooltip('Add Patient'));
      await tester.pumpAndSettle();
      expect(find.text('PATIENT IDENTITY'), findsOneWidget);
      expect(find.text('CONTACT & DEMOGRAPHICS'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('PATIENT IDENTITY'), findsNothing);

      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      expect(find.text('Edit Patient'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);
    },
  );

  testWidgets(
    'AdminPatientDetailScreen renders Pure Dark profile, safety pills, overview metrics, and tabbed records',
    (tester) async {
      await pumpScreen(
        tester,
        screen: const AdminPatientDetailScreen(
          patient: {
            'id': 50,
            'first_name': 'Aarav',
            'surname': 'Kumar',
            'phone': '9876543210',
            'global_patient_id': 'UHID-2026-001',
            'patient_reg_no': 'REG-001',
            'age': 32,
            'gender': 'Male',
            'status': 1,
          },
        ),
        size: const Size(412, 915),
        theme: AppTheme.pureDarkTheme,
      );

      expect(find.text('Patient Profile'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Refer to Branch'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);

      await tester.scrollUntilVisible(
        find.text('MED-2026-01'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('MED-2026-01'), findsOneWidget);
      expect(find.text('Asthma'), findsOneWidget);
      expect(find.text('Penicillin'), findsOneWidget);

      // Jump to Visits tab
      await tester.ensureVisible(find.text('Visits (1)'));
      await tester.tap(find.text('Visits (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Root Canal Therapy'), findsOneWidget);

      // Jump to Lab Cases tab
      await tester.ensureVisible(find.text('Lab Cases (1)'));
      await tester.tap(find.text('Lab Cases (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Zirconia Crown'), findsOneWidget);
      expect(find.text('3D Scans & Attachments'), findsOneWidget);

      // Verify Refer to Branch renders cleanly in Light theme as well.
      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();
      await pumpScreen(
        tester,
        screen: const AdminPatientDetailScreen(
          patient: {
            'id': 50,
            'first_name': 'Aarav',
            'surname': 'Kumar',
            'phone': '9876543210',
            'global_patient_id': 'UHID-2026-001',
            'patient_reg_no': 'REG-001',
            'age': 32,
            'gender': 'Male',
            'status': 1,
          },
        ),
        size: const Size(412, 915),
        theme: AppTheme.lightTheme,
      );
      expect(find.text('Refer to Branch'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
    },
  );

  testWidgets(
    'ClinicMessagesScreen renders encrypted inbox threads, bubbles, and composer across Pure Dark theme',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final themeCtrl = _StubUiThemeController()
        ..setThemeMode(AppThemeMode.pureDark);

      Get
        ..put<ThemeController>(themeCtrl)
        ..put<ApiServices>(_StubPatientFlowApiServices())
        ..put<AuthController>(_StubAuthController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.pureDarkTheme,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );
      unawaited(Get.to<void>(() => const ClinicMessagesScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.text('Patient Inbox'), findsOneWidget);
      expect(find.text('Encrypted Messaging'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Is my crown ready for fitting?'), findsOneWidget);
      expect(find.text('Yes, scheduled for tomorrow morning.'), findsOneWidget);
      expect(find.text('Write an encrypted message...'), findsOneWidget);
    },
  );
}
