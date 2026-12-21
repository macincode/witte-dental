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
import 'package:witte_dental_pms/features/clinical_ops/presentation/pages/clinical_ops_screen.dart';
import 'package:witte_dental_pms/features/patients/presentation/widgets/patient_safety_alerts_banner.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/loyalty_membership_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/memberships_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/tele_dentistry_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/widgets/lab_case_attachments_sheet.dart';
import 'package:witte_dental_pms/features/settings/legal_document_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/medical_reports_section.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';
import 'package:witte_dental_pms/features/treatments/presentation/widgets/treatment_booking_sheet.dart';

class _StubRemainingAuthRepo extends AuthRepository {
  _StubRemainingAuthRepo()
    : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubRemainingAuthController extends AuthController {
  _StubRemainingAuthController() : super(_StubRemainingAuthRepo());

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

  @override
  User? get currentUser => _user;

  @override
  bool get isPatient => true;

  @override
  int? get activeHospitalId => 1;

  @override
  Map<String, dynamic>? get selectedMember => const {
    'id': 10,
    'first_name': 'Aarav',
    'surname': 'Kumar',
    'phone': '9876543210',
    'global_patient_id': 'UHID-2026-001',
    'hospital_id': 1,
  };

  @override
  bool hasModuleAccess(String module) => true;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubRemainingApiServices extends ApiServices {
  _StubRemainingApiServices({this.alerts = const []});

  final List<Map<String, dynamic>> alerts;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.patientClinicalAlerts) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {'alerts': alerts, 'medical_history_alerts': const []},
        },
      );
    }
    if (path == ApiEndpoints.getMedicalCategories) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {'id': 1, 'name': 'Radiology'},
            {'id': 2, 'name': 'Blood Panel'},
          ],
        },
      );
    }
    if (path == ApiEndpoints.getPatientMedicalReport) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 91,
              'category_id': 1,
              'category_name': 'Radiology',
              'medical_document': 'Panoramic X-Ray PDF',
              'document': 'reports/opg_2026.pdf',
              'created_at': '2026-12-10 10:00:00',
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
              'caseCode': 'LAB-2026-41',
              'caseType': 'Zirconia Crown #16',
              'labName': 'Precision Dental Lab',
              'dueDate': '2026-12-22',
              'stage': 'in_fabrication',
            },
          ],
        },
      );
    }
    if (path.startsWith(ApiEndpoints.labCasesAttachments)) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'attachments': [
              {
                'id': 1,
                'file_name': 'upper_arch_scan.stl',
                'file_type': 'stl',
                'notes': 'Shade A2 margin check',
              },
            ],
            'updates': [
              {
                'partner_name': 'Precision Dental Lab',
                'stage': 'Milling',
                'qc_status': 'Passed',
                'comment': 'Margin fit verified',
                'tracking_number': 'TRK-8841',
              },
            ],
          },
        },
      );
    }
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
              'status': '1',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.membershipPlans) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'name': 'Smile Care Annual',
              'plan_type': 'family',
              'price': 2499,
              'discount_pct': 15,
              'max_members': 4,
              'validity_months': 12,
              'included_services': [
                {'name': 'Annual Checkup', 'quota': 2},
              ],
            },
          ],
        },
      );
    }
    if (path.startsWith(ApiEndpoints.memberships)) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 12,
              'patient_name': 'Aarav Kumar',
              'plan_name': 'Smile Care Annual',
              'status': 'active',
              'end_date': '2027-12-01',
              'benefit_usage': [
                {'name': 'Scaling', 'used': 1, 'quota': 2},
              ],
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.loyaltyWallet) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'wallet': {
              'points_balance': 350,
              'cash_balance': 350,
              'tier': 'gold',
              'referral_code': 'AARAV26',
            },
            'transactions': [
              {
                'description': 'Checkup Bonus',
                'points': 150,
                'created_at': '2026-12-01',
              },
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.refills) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'medicine_name': 'Chlorhexidine Mouthwash',
              'requested_qty': 2,
              'status': 'requested',
              'patient_name': 'Aarav Kumar',
            },
          ],
        },
      );
    }
    if (path == '${ApiEndpoints.teleDentistry}/overview') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'consults': [
              {
                'id': 1,
                'meeting_code': 'ROOM-401',
                'patient_name': 'Aarav Kumar',
                'doctor_name': 'Priya Nair',
                'chief_complaint': 'Post-extraction sensitivity',
                'scheduled_at': '2026-12-22 10:30:00',
                'status': 'scheduled',
                'meeting_url': 'https://witte.macincode.com/meet/ROOM-401',
              },
            ],
            'journeys': [
              {
                'id': 2,
                'patient_name': 'Aarav Kumar',
                'journey_type': '7-Day Recovery Check-In',
                'due_at': '2026-12-24 09:00:00',
                'status': 'pending',
                'symptom_score': 4,
                'pain_flag': false,
                'swelling_flag': false,
                'bleeding_flag': false,
              },
            ],
            'patients': const [],
            'doctors': [
              {'id': 7, 'name': 'Priya Nair'},
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.loyaltyReceiptVault) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 55,
              'invoice_no': 'INV-9001',
              'branch_name': 'Witte Main Clinic',
              'category': 'clinic',
              'payment_mode': 'upi',
              'date': '2026-12-10',
              'paid_amount': 1200,
              'wallet_credit_used': 100,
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
    if (path == ApiEndpoints.getPatientMedicalReport) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 91,
              'category_id': 1,
              'category_name': 'Radiology',
              'medical_document': 'Panoramic X-Ray PDF',
              'document': 'reports/opg_2026.pdf',
              'created_at': '2026-12-10 10:00:00',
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

  Future<void> pumpScreen(
    WidgetTester tester, {
    required Widget screen,
    required Size size,
    required ThemeData theme,
    List<Map<String, dynamic>> alerts = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get
      ..put<ApiServices>(_StubRemainingApiServices(alerts: alerts))
      ..put<AuthController>(_StubRemainingAuthController());

    await tester.pumpWidget(GetMaterialApp(theme: theme, home: screen));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'LegalDocumentScreen renders ThemeAwareAppBar and switches sections across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: LegalDocumentScreen(
            onRequestAccountDeletion: () {},
          ),
          size: const Size(390, 844),
          theme: theme,
        );

        expect(find.byType(ThemeAwareAppBar), findsOneWidget);
        expect(find.byType(AppBarActionButton), findsOneWidget);
        expect(find.text('Privacy Policy'), findsWidgets);

        await tester.tap(find.text('Deletion'));
        await tester.pumpAndSettle();
        expect(find.text('Account & Data Deletion'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'PatientSafetyAlertsBanner adapts verified and critical states across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: PatientSafetyAlertsBanner(patientId: 10),
            ),
          ),
          size: const Size(390, 844),
          theme: theme,
          alerts: const [
            {
              'id': 1,
              'severity': 'critical',
              'title': 'Penicillin Allergy',
              'is_derived': false,
            },
          ],
        );

        expect(find.text('Clinical Safety Alerts (1 Active)'), findsOneWidget);
        expect(find.text('[CRITICAL] Penicillin Allergy'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'MedicalReportsSection and ClinicalOpsScreen lab_cases render modern cards across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const Scaffold(
            body: MedicalReportsSection(patientId: 10),
          ),
          size: const Size(390, 844),
          theme: theme,
        );

        expect(find.text('All (1)'), findsOneWidget);
        expect(find.text('Panoramic X-Ray PDF'), findsOneWidget);

        await tester.ensureVisible(find.text('Blood Panel (0)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Blood Panel (0)'));
        await tester.pumpAndSettle();
        expect(find.byType(HospitalEmptyState), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpScreen(
          tester,
          screen: const ClinicalOpsScreen(module: 'lab_cases'),
          size: const Size(390, 844),
          theme: theme,
        );
        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsNothing);
        expect(find.text('Aarav Kumar'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'LabCaseAttachmentsSheet and TreatmentBookingSheet render cleanly',
    (tester) async {
      await pumpScreen(
        tester,
        screen: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => LabCaseAttachmentsSheet.showAttachments(
                  ctx,
                  labCase: const {'id': 401, 'case_code': 'LAB-2026-41'},
                  readOnly: true,
                ),
                child: const Text('Open Scans'),
              ),
            ),
          ),
        ),
        size: const Size(390, 844),
        theme: AppTheme.pureDarkTheme,
      );

      await tester.tap(find.text('Open Scans'));
      await tester.pumpAndSettle();
      expect(find.text('3D Scans & Lab Timeline'), findsOneWidget);
      expect(find.text('Scans & Files'), findsOneWidget);
      expect(find.text('Attached Scans & Files (1)'), findsOneWidget);
      expect(find.text('upper_arch_scan.stl'), findsOneWidget);
      expect(find.text('Two-Way Portal Updates (1)'), findsOneWidget);
      expect(find.text('Attach 3D Scan / File'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpScreen(
        tester,
        screen: const Scaffold(
          body: TreatmentBookingSheet(
            patientId: 10,
            patientName: 'Aarav Kumar',
            treatmentId: 'TR-101',
            serviceId: 5,
            treatmentLabel: 'Ceramic Crown',
            tooth: '16',
          ),
        ),
        size: const Size(390, 844),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Book Treatment Appointment'), findsOneWidget);
      expect(find.text('Confirm Booking'), findsOneWidget);
    },
  );

  testWidgets(
    'MembershipsScreen renders dedicated Memberships & Plans and Enrollments without Loyalty tabs',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const MembershipsScreen(),
          size: const Size(390, 844),
          theme: theme,
        );

        expect(find.text('Memberships & Plans'), findsOneWidget);
        expect(find.text('Smile Care Annual'), findsWidgets);
        expect(find.text('Active Enrollments (1)'), findsOneWidget);
        expect(find.text('Loyalty Wallet'), findsNothing);
        expect(find.text('Receipt Vault'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'LoyaltyMembershipScreen renders dedicated 3-tab Loyalty & Refills flow across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const LoyaltyMembershipScreen(),
          size: const Size(390, 844),
          theme: theme,
        );

        expect(find.text('Loyalty & Refills'), findsOneWidget);
        expect(find.text('Memberships'), findsNothing);
        expect(find.text('Redeem Points'), findsOneWidget);
        expect(find.text('Checkup Bonus'), findsOneWidget);

        await tester.ensureVisible(find.text('Refills'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Refills'));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(FilterChip, 'Requested'), findsOneWidget);
        expect(find.text('Chlorhexidine Mouthwash (x2)'), findsOneWidget);

        await tester.ensureVisible(find.text('Receipt Vault'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Receipt Vault'));
        await tester.pumpAndSettle();
        expect(find.text('INV-9001 • Witte Main Clinic'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'TeleDentistryScreen renders Video Consults, Post-Op & Recalls filters, and unified cards across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpScreen(
          tester,
          screen: const TeleDentistryScreen(),
          size: const Size(390, 844),
          theme: theme,
        );

        expect(find.text('Tele-Dentistry & Recalls'), findsOneWidget);
        expect(find.text('Video Consults (1)'), findsOneWidget);
        expect(find.text('Post-Op & Recalls (1)'), findsOneWidget);
        expect(find.text('ROOM-401'), findsOneWidget);
        expect(find.text('Post-extraction sensitivity'), findsOneWidget);
        expect(find.text('Join Room'), findsOneWidget);

        await tester.ensureVisible(find.text('Post-Op & Recalls (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Post-Op & Recalls (1)'));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(FilterChip, 'Red Flag'), findsOneWidget);
        expect(find.text('7-Day Recovery Check-In'), findsOneWidget);
        expect(find.text('Check-In'), findsWidgets);

        await tester.tap(find.text('Check-In').last);
        await tester.pumpAndSettle();
        expect(find.text('Post-Op Symptom Check-In'), findsOneWidget);
        Navigator.of(tester.element(find.text('Post-Op Symptom Check-In'))).pop();
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );
}
