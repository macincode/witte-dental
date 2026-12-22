import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/patients/patient_book_appointment_screen.dart';
import 'package:witte_dental_pms/features/patients/patient_my_details_screen.dart';
import 'package:witte_dental_pms/features/patients/patient_portal_screens.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/witte_copilot_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class _StubPortalAuthRepo extends AuthRepository {
  _StubPortalAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubPortalAuthController extends AuthController {
  _StubPortalAuthController() : super(_StubPortalAuthRepo());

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
    'email': 'aarav@wittedental.test',
    'phone': '9876543210',
    'global_patient_id': 'UHID-2026-001',
    'age': 29,
    'gender': 'Male',
    'hospital_id': 1,
  });

  @override
  User? get currentUser => _user;

  @override
  bool get isPatient => true;

  @override
  Map<String, dynamic>? get selectedMember => _selected.value;

  @override
  int? get activeHospitalId => 1;

  @override
  Map<String, dynamic>? get currentHospital => const {
    'id': 1,
    'name': 'Witte Main Clinic',
  };

  @override
  List<dynamic> get patientMembers => const [
    {
      'id': 10,
      'first_name': 'Aarav',
      'surname': 'Kumar',
      'phone': '9876543210',
      'global_patient_id': 'UHID-2026-001',
    },
    {
      'id': 11,
      'first_name': 'Diya',
      'surname': 'Kumar',
      'phone': '9876543210',
      'global_patient_id': 'UHID-2026-002',
    },
  ];

  @override
  bool hasModuleAccess(String module) => true;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubPortalApiServices extends ApiServices {
  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.getDoctorList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 7,
              'name': 'Priya Nair',
              'department_name': 'Endodontics',
              'consultation_fee': 500,
              'status': '1',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.getMedicalRecords) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'patient_id': 10,
              'med_ran_id': 'MED-2026-01',
              'astjma': '1',
              'diabets': '0',
              'other_conditions': 'Mild seasonal allergy',
            },
          ],
        },
      );
    }
    if (path.contains('/payment-history') || path.contains('patient_payment')) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 501,
              'description': 'Scaling & Polishing',
              'amount': 1500,
              'paid_amt': 1500,
              'payment_mode': 'online',
              'status': 'paid',
              'created_at': '2026-12-10 11:00:00',
            },
          ],
        },
      );
    }
    if (path.contains('by_global_id') || path.contains('global')) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'id': 10,
            'first_name': 'Aarav',
            'surname': 'Kumar',
            'phone': '9876543210',
            'email': 'aarav@wittedental.test',
            'age': 29,
            'gender': 'Male',
            'global_patient_id': 'UHID-2026-001',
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

  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.patientAppointmentList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 101,
              'apt_id': 'APT-101',
              'treatment_name': 'Root Canal Review',
              'doctor_name': 'Dr. Priya Nair',
              'appointment_date': '2026-12-22',
              'appointment_time': '10:30 AM',
              'appointment_status': 'Scheduled',
              'tooth_no': '16',
              'treatment_method': 'Endodontics',
              'hospital_name': 'Witte Main Clinic',
              'total': 4500,
            },
            {
              'id': 102,
              'apt_id': 'APT-102',
              'treatment_name': 'Routine Scaling',
              'doctor_name': 'Dr. Karthik Rao',
              'appointment_date': '2026-12-01',
              'appointment_time': '04:00 PM',
              'appointment_status': 'Completed',
              'tooth_no': 'Full Mouth',
              'treatment_method': 'Prophylaxis',
              'hospital_name': 'Witte Main Clinic',
              'total': 1500,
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
              'date': '2026-12-10',
              'sum': 480,
              'prescription': [
                {
                  'id': 201,
                  'patient_id': 10,
                  'sub_name': 'Amoxicillin 500mg',
                  'quantity': 10,
                  'morning': 1,
                  'night': 1,
                  'total_amt': 280,
                  'paid_amt': 280,
                  'prescription_payment_id': 'RX-201',
                  'status': 'Paid',
                },
                {
                  'id': 202,
                  'patient_id': 10,
                  'sub_name': 'Ketorolac DT',
                  'quantity': 6,
                  'morning': 1,
                  'evening': 1,
                  'total_amt': 200,
                  'paid_amt': 0,
                  'status': 'Unpaid',
                },
              ],
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.listPaymentTrans) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 301,
              'total_amt': 4500,
              'discount': 0,
              'paid_amt': 2000,
              'balance': 2500,
              'payment_status': 'Partial',
              'services': [
                {
                  'appointment_id': 101,
                  'patient_id': 10,
                  'patient_treatment': {
                    'type': 'tooth',
                    'tooth': '16',
                    'problem': {'name': 'Root Canal Review'},
                  },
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

  Future<void> pumpPortalScreen(
    WidgetTester tester, {
    required Widget screen,
    required Size size,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get
      ..put<ApiServices>(_StubPortalApiServices())
      ..put<AuthController>(_StubPortalAuthController());

    await tester.pumpWidget(GetMaterialApp(theme: theme, home: screen));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'PatientAppointmentsScreen renders KPIs, filter chips, and cards across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpPortalScreen(
          tester,
          screen: const PatientAppointmentsScreen(embedded: true),
          size: const Size(360, 640),
          theme: theme,
        );

        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.byType(AppBarActionButton), findsNWidgets(2));
        expect(find.text('My Appointments'), findsOneWidget);
        expect(find.text('Total Visits'), findsOneWidget);
        expect(find.text('Upcoming Visits (1)'), findsOneWidget);
        expect(find.text('Past & Other Visits (1)'), findsOneWidget);
        expect(find.text('22'), findsOneWidget);
        expect(find.text('DEC'), findsNWidgets(2));
        expect(find.text('Root Canal Review'), findsWidgets);
        expect(find.text('Routine Scaling'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }

      await pumpPortalScreen(
        tester,
        screen: const PatientAppointmentsScreen(embedded: true),
        size: const Size(390, 844),
        theme: AppTheme.lightTheme,
      );
      await tester.tap(find.text('Root Canal Review').first);
      await tester.pumpAndSettle();
      expect(find.text('Treatment Method'), findsOneWidget);
      expect(find.text('Endodontics'), findsOneWidget);
      Navigator.of(tester.element(find.text('Treatment Method'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Completed'));
      await tester.pumpAndSettle();
      expect(find.text('Routine Scaling'), findsOneWidget);
      expect(find.text('Root Canal Review'), findsNothing);

      await tester.tap(find.text('Total Visits'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Root');
      await tester.pumpAndSettle();
      expect(find.text('Root Canal Review'), findsOneWidget);
      expect(find.text('Routine Scaling'), findsNothing);
    },
  );

  testWidgets(
    'PatientPrescriptionsScreen renders calendar date-badge cards, search, detail sheet, and Paid/Unpaid filter',
    (tester) async {
      await pumpPortalScreen(
        tester,
        screen: const PatientPrescriptionsScreen(embedded: true),
        size: const Size(360, 640),
        theme: AppTheme.pureDarkTheme,
      );

      expect(find.text('My Prescriptions'), findsOneWidget);
      expect(find.text('Total Meds'), findsOneWidget);
      expect(find.text('Recorded / Paid'), findsOneWidget);
      expect(find.text('10'), findsWidgets);
      expect(find.text('DEC'), findsWidgets);
      expect(find.text('Amoxicillin 500mg'), findsOneWidget);
      expect(find.text('Ketorolac DT'), findsOneWidget);
      expect(find.text('Morning'), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNWidgets(2));

      await tester.tap(find.text('Amoxicillin 500mg'));
      await tester.pumpAndSettle();
      expect(find.text('Dosage Schedule'), findsOneWidget);
      expect(find.text('Morning, Night'), findsOneWidget);
      Navigator.of(tester.element(find.text('Dosage Schedule'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Unpaid'));
      await tester.pumpAndSettle();
      expect(find.text('Ketorolac DT'), findsOneWidget);
      expect(find.text('Amoxicillin 500mg'), findsNothing);

      await tester.tap(find.text('Total Meds'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Amox');
      await tester.pumpAndSettle();
      expect(find.text('Amoxicillin 500mg'), findsOneWidget);
      expect(find.text('Ketorolac DT'), findsNothing);
    },
  );

  testWidgets(
    'PatientMyDetailsScreen removes top patient details card, renders safety banner, shortcuts, Demographics, and unified tab cards',
    (tester) async {
      await pumpPortalScreen(
        tester,
        screen: const PatientMyDetailsScreen(embedded: true),
        size: const Size(360, 640),
        theme: AppTheme.lightTheme,
      );

      expect(find.text('My Clinical Record'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsNothing);
      expect(find.text('UHID: UHID-2026-001'), findsOneWidget);
      expect(find.text('Visits'), findsOneWidget);
      expect(find.text('Plans'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Rx'), findsOneWidget);
      expect(find.text('AI Clinical Summary'), findsOneWidget);
      expect(find.text('Demographics & Emergency Contact'), findsOneWidget);

      await tester.tap(find.text('Visits (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Visit History (2)'), findsOneWidget);
      expect(find.text('Root Canal Review'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

      await tester.ensureVisible(find.text('Prescriptions (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prescriptions (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Prescriptions (2)'), findsWidgets);
      expect(find.text('Amoxicillin 500mg'), findsOneWidget);
      expect(find.text('Morning'), findsNothing);
    },
  );

  testWidgets(
    'PatientPaymentsScreen renders Cumulative Payments metrics, calendar payment cards, search/filter, and Visits/Prescriptions tabs',
    (tester) async {
      await pumpPortalScreen(
        tester,
        screen: const PatientPaymentsScreen(embedded: true),
        size: const Size(360, 640),
        theme: AppTheme.darkTheme,
      );

      expect(find.text('My Payments'), findsOneWidget);
      expect(find.text('Cumulative Payments'), findsOneWidget);
      expect(find.text('Billed'), findsOneWidget);
      expect(find.text('Paid'), findsWidgets);
      expect(find.text('Due'), findsWidgets);
      expect(find.widgetWithText(FilterChip, 'Paid'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Due'), findsOneWidget);
      expect(find.text('Visit Bill'), findsOneWidget);
      expect(find.text('Root Canal Review'), findsWidgets);
      expect(find.text('Collect'), findsNothing);
      expect(find.text('Pay Due'), findsNothing);

      await tester.tap(find.text('Root Canal Review').first);
      await tester.pumpAndSettle();
      expect(find.text('Due Balance'), findsOneWidget);
      Navigator.of(tester.element(find.text('Due Balance'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Paid'));
      await tester.pumpAndSettle();
      expect(find.text('Visit Bill'), findsNothing);
      expect(find.text('Receipt'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Due'));
      await tester.pumpAndSettle();
      expect(find.text('Visit Bill'), findsOneWidget);
      expect(find.text('Receipt'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'All'));
      await tester.pumpAndSettle();
      expect(find.text('Visit Bill'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Root');
      await tester.pumpAndSettle();
      expect(find.text('Visit Bill'), findsOneWidget);

      await tester.tap(find.text('Prescriptions (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Prescription Billing'), findsOneWidget);
      expect(find.text('Rx Bill'), findsOneWidget);
      expect(find.text('Prescription Bill'), findsOneWidget);
    },
  );

  testWidgets(
    'PatientBookAppointmentScreen renders 3-step booking flow, ChoiceChips, and currency-aware fee',
    (tester) async {
      await pumpPortalScreen(
        tester,
        screen: const PatientBookAppointmentScreen(),
        size: const Size(390, 844),
        theme: AppTheme.pureDarkTheme,
      );

      expect(find.text('Book Appointment'), findsOneWidget);
      expect(find.text('Booking For'), findsOneWidget);
      expect(find.text('Dentist & Visit Reason'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(5));

      await tester.scrollUntilVisible(
        find.text('Confirm Appointment'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Preferred Date & Time'), findsOneWidget);
      expect(find.text('Confirm Appointment'), findsOneWidget);
    },
  );

  testWidgets(
    'PatientHistoryScreen, PatientFamilyScreen, PatientEnquiryScreen, and WitteCopilotScreen render modern patient UI',
    (tester) async {
      await pumpPortalScreen(
        tester,
        screen: const PatientHistoryScreen(),
        size: const Size(390, 844),
        theme: AppTheme.lightTheme,
      );
      expect(find.text('Medical History & Reports'), findsOneWidget);
      expect(find.text('MED-2026-01'), findsOneWidget);
      expect(find.text('Asthma'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpPortalScreen(
        tester,
        screen: const PatientFamilyScreen(),
        size: const Size(390, 844),
        theme: AppTheme.darkTheme,
      );
      expect(find.text('Family Members'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Diya Kumar'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Switch'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpPortalScreen(
        tester,
        screen: const PatientEnquiryScreen(),
        size: const Size(390, 844),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Clinic Enquiry'), findsOneWidget);
      expect(find.text('Message Your Care Team'), findsOneWidget);
      expect(find.text('Appointment Help'), findsOneWidget);
      await tester.tap(find.text('Appointment Help'));
      await tester.pump();
      expect(find.text('Appointment Help: '), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpPortalScreen(
        tester,
        screen: const WitteCopilotScreen(),
        size: const Size(390, 844),
        theme: AppTheme.lightTheme,
      );
      expect(find.text('AI Care Assistant'), findsOneWidget);
      expect(find.text('Your Private Care Assistant'), findsOneWidget);
    },
  );
}
