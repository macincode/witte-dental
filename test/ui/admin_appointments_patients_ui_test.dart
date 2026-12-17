import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_appointment_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/controllers/admin_patient_controller.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/appointment_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/patient_screen.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';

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

    Get
      ..put<ApiServices>(ApiServices())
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
    },
  );
}
