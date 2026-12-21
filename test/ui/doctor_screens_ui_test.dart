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
import 'package:witte_dental_pms/features/admin/presentation/pages/inquiries_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inquiry_list_management.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/clinical_ops/presentation/pages/chairside_queue_screen.dart';
import 'package:witte_dental_pms/features/clinical_ops/presentation/pages/clinical_ops_screen.dart';
import 'package:witte_dental_pms/features/doctors/doctor_appointments_screen.dart';
import 'package:witte_dental_pms/features/doctors/doctor_dashboard.dart';
import 'package:witte_dental_pms/features/doctors/doctor_earnings_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/flying_roster_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/referrals_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/specialty_vitals_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/tele_dentistry_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/waitlist_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/witte_copilot_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/witte_scanner_screen.dart';
import 'package:witte_dental_pms/features/shared/screens/dedicated_timeline_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';

class _StubDoctorAuthRepo extends AuthRepository {
  _StubDoctorAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubDoctorAuthController extends AuthController {
  _StubDoctorAuthController({this.enableTimeline = false})
    : super(_StubDoctorAuthRepo());

  final bool enableTimeline;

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
  bool hasModuleAccess(String module) =>
      enableTimeline || module != 'timeline';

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

class _StubDoctorSecurityService extends SecurityService {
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
              'caseType': 'Zirconia Crown',
              'shade': 'A2',
              'labName': 'Precision Dental Lab',
              'dueDate': '2026-12-22',
              'stage': 'In Fabrication',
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
                'stage': 'In Fabrication',
                'qc_status': 'Passed',
                'comment': 'Margin sealed',
              },
            ],
          },
        },
      );
    }
    if (path.contains('sketch-awb')) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'margin_type': 'Heavy Chamfer',
            'pontic_design': 'Ovate',
            'cervical_shade': 'A3',
            'middle_shade': 'A2',
            'incisal_shade': 'A1',
            'courier_name': 'BlueDart',
            'awb_number': 'BD-998877',
            'awb_status': 'In Transit to Lab',
          },
        },
      );
    }
    if (path == ApiEndpoints.referrals) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 701,
              'patient_id': 88,
              'patient_name': 'Aarav Kumar',
              'from_hospital_id': 1,
              'to_hospital_id': 2,
              'from_hospital_name': 'Witte Main Clinic',
              'to_hospital_name': 'Witte West End',
              'specialty': 'Endodontics',
              'urgency': 'urgent',
              'status': 'referred',
              'reason': 'Calcified MB2 canal retreat',
              'created_at': '2026-12-20T09:30:00',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.referralsMeta) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'current_hospital_id': 1,
            'branches': [
              {'id': 1, 'name': 'Witte Main Clinic'},
              {'id': 2, 'name': 'Witte West End'},
            ],
            'doctors': [
              {'id': 31, 'name': 'Priya Nair'},
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.getPatientList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {'id': 88, 'first_name': 'Aarav', 'surname': 'Kumar'},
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
                'id': 801,
                'patient_name': 'Aarav Kumar',
                'doctor_name': 'Priya Nair',
                'chief_complaint': 'Post-crown sensitivity',
                'meeting_code': 'TD-801',
                'meeting_url': 'https://meet.wittedental.test/td-801',
                'status': 'scheduled',
                'scheduled_at': '2026-12-21T14:00:00',
              },
            ],
            'journeys': [
              {
                'id': 901,
                'patient_name': 'Meera Menon',
                'journey_type': '48h Extraction Check-In',
                'due_at': '2026-12-21T16:00:00',
                'status': 'pending',
                'pain_flag': true,
                'swelling_flag': false,
                'bleeding_flag': false,
                'symptom_score': 2,
                'patient_notes': 'Throbbing ache near #36',
              },
            ],
            'patients': [
              {'id': 88, 'first_name': 'Aarav', 'surname': 'Kumar'},
            ],
            'doctors': [
              {'id': 31, 'name': 'Priya Nair'},
            ],
          },
        },
      );
    }
    if (path == '${ApiEndpoints.waitlist}/overview') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'entries': [
              {
                'id': 601,
                'patient_name': 'Aarav Kumar',
                'doctor_name': 'Priya Nair',
                'priority': 'urgent',
                'status': 'waiting',
                'preferred_date': '2026-12-22',
                'preferred_slot': 'Morning (10AM-1PM)',
                'service_notes': 'Severe sensitivity on biting',
              },
            ],
            'patients': [
              {'id': 88, 'first_name': 'Aarav', 'surname': 'Kumar'},
            ],
            'doctors': [
              {'id': 31, 'name': 'Priya Nair'},
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.queueBoard) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'items': [
              {
                'id': 911,
                'patient_name': 'Aarav Kumar',
                'treatment_name': 'Crown Prep #16',
                'doctor_name': 'Dr. Priya Nair',
                'appointment_time': '10:30 AM',
                'queue_stage': 'waiting',
                'wait_minutes': 12,
                'chair_minutes': 0,
                'operatory_id': 1,
              },
            ],
            'operatories': [
              {'id': 1, 'name': 'Chair 1 · Main Suite'},
              {'id': 2, 'name': 'Chair 2 · Ortho Bay'},
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.scannerScan) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'meta': {'currency_symbol': '₹'},
          'summary': {
            'total_findings': 1,
            'critical_count': 1,
            'value_at_risk': 8500,
          },
          'items': [
            {
              'scan_id': 'rev-1',
              'scope': 'revenue',
              'priority': 'critical',
              'score': 92,
              'title': 'Unpaid Crown Balance',
              'subtitle': 'Aarav Kumar has ₹8,500 overdue past 14 days',
              'estimated_value': 8500,
              'action_type': 'send_reminder',
              'action_label': 'Send Reminder',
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
          'status': true,
          'data': [
            {
              'id': 501,
              'doctor_id': 31,
              'appointment_id': 'APT-501',
              'patient_id': 88,
              'patient_first_name': 'Aarav',
              'patient_surname': 'Kumar',
              'appointment_time': '10:30 AM',
              'appointment_date': '2026-12-21',
              'treatment_plan': 'Zirconia Crown Prep • Tooth #16',
              'appointment_status': 'Scheduled',
            },
            {
              'id': 502,
              'doctor_id': 31,
              'appointment_id': 'APT-502',
              'patient_id': 89,
              'patient_first_name': 'Meera',
              'patient_surname': 'Menon',
              'appointment_time': '09:15 AM',
              'appointment_date': '2026-12-21',
              'treatment_plan': 'Root Canal Obturation • Tooth #36',
              'appointment_status': 'Completed',
            },
          ],
        },
      );
    }
    if (path == '${ApiEndpoints.flyingRoster}/overview') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'rosters': [
              {
                'id': 301,
                'doctor_name': 'Priya Nair',
                'branch_name': 'Witte West End',
                'shift_date': '2026-12-22',
                'start_time': '09:00',
                'end_time': '13:00',
                'role_notes': 'Implantology OPD',
              },
            ],
            'attendances': [
              {
                'id': 302,
                'user_name': 'Dr. Priya Nair',
                'work_date': '2026-12-21',
                'check_in_at': '09:02 AM',
                'check_out_at': '01:05 PM',
                'hours_worked': 4.0,
              },
            ],
            'doctors': [
              {'id': 31, 'name': 'Priya Nair'},
            ],
            'branches': [
              {'id': 2, 'name': 'Witte West End'},
            ],
          },
        },
      );
    }
    if (path == '${ApiEndpoints.specialtyClinical}/vitals') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'logs': [
              {
                'id': 110,
                'patient_name': 'Aarav Kumar',
                'asa_grade': 'II',
                'bp_systolic': 148,
                'bp_diastolic': 92,
                'spo2_pct': 97,
                'la_drug': '2% Lidocaine w/ 1:100k Epi',
                'la_carpules': 2.0,
                'safety_alert': 'Elevated BP — monitor prior to Epi',
              },
            ],
            'patients': [
              {'id': 88, 'first_name': 'Aarav', 'surname': 'Kumar'},
            ],
          },
        },
      );
    }
    if (path == '${ApiEndpoints.specialtyClinical}/flowsheets') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'records': [
              {
                'id': 111,
                'patient_name': 'Meera Menon',
                'specialty_type': 'endo',
                'title': 'Rotary Root Canal Sheet',
                'tooth_number': 36,
                'clinical_data': {
                  'primary_metric': 'WL 21.5mm',
                  'notes_udi': 'F2 ProTaper Gold',
                },
              },
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.copilotCommands) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'ai_config': {'ai_mode': 'local', 'provider': 'none'},
          'commands': [
            {
              'command': '/today',
              'label': 'Today Schedule',
              'description': 'View active clinic appointments.',
            },
            {
              'command': '/dues',
              'label': 'Pending Dues',
              'description': 'Check outstanding invoices.',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.copilotSessions) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 101,
              'title': 'Today Schedule & Chair Load',
              'last_provider_used': 'local-deterministic',
              'message_count': 2,
              'updated_at': '2026-12-21T10:00:00',
            },
            {
              'id': 102,
              'title': 'Pending Crown Lab Orders',
              'last_provider_used': 'gemini',
              'message_count': 4,
              'updated_at': '2026-12-20T16:30:00',
            },
            {
              'id': 103,
              'title': 'Overdue Recall List',
              'last_provider_used': 'local-deterministic',
              'message_count': 3,
            },
            {
              'id': 104,
              'title': 'Patient UHID-2026 Summary',
              'last_provider_used': 'local-deterministic',
              'message_count': 2,
            },
          ],
        },
      );
    }
    if (path == '${ApiEndpoints.copilotSessions}/101') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'title': 'Today Schedule & Chair Load',
          'messages': [
            {'sender': 'user', 'content': '/today'},
            {
              'sender': 'assistant',
              'content': '14 visits scheduled today across 3 operatories.',
              'provider_used': 'local-deterministic',
              'citations': [
                {'label': 'Appointments', 'route': '/appointments'},
              ],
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
    if (path == ApiEndpoints.copilotChat) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'session_id': 101,
          'answer':
              '### Daily Clinic Summary\n'
              '**Confirmed Visits:** 14\n'
              '**Pending Dues:** ₹12,500\n'
              '- Review urgent recall for `UHID-2026-088`\n'
              '1. Confirm afternoon chair allocations\n'
              '> Note: Check **2** overdue lab deliveries\n'
              '| Queue | Count |\n'
              '| --- | --- |\n'
              '| Waiting | 3 |',
          'provider_used': 'local-deterministic',
          'citations': [
            {'label': 'Chair Queue', 'route': '/queue'},
          ],
        },
      );
    }
    if (path == ApiEndpoints.clinicalAiExtractComplaint) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'pain_score': 8,
            'duration': '3 days',
            'urgency': 'High',
          },
        },
      );
    }
    if (path == ApiEndpoints.clinicalAiDifferentialDx) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'differentials': [
              {
                'icd10': 'K04.0',
                'cdt': 'D3330',
                'diagnosis': 'Acute Irreversible Pulpitis',
                'suggested_plan': 'Endodontic access & RCT consultation',
              },
            ],
          },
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
    if (path == ApiEndpoints.getEnquiryList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'notifications': [
            {
              'id': 201,
              'notification_id': 201,
              'first_name': 'Sneha',
              'surname': 'Iyer',
              'phone': '+91 9876543210',
              'message': 'Follow up on orthodontic aligner fit',
              'doctor_status': 'waiting',
              'created_at': '2026-12-21T10:15:00',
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

Future<void> _pumpDoctorWidget(
  WidgetTester tester, {
  required Widget screen,
  required ThemeData theme,
  bool pushed = false,
  bool enableTimeline = false,
  bool settle = true,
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
    ..put<SecurityService>(_StubDoctorSecurityService())
    ..put<AuthController>(_StubDoctorAuthController(enableTimeline: enableTimeline));

  await tester.pumpWidget(
    GetMaterialApp(
      theme: theme,
      home: pushed ? const Scaffold(body: SizedBox.shrink()) : screen,
    ),
  );
  if (pushed) {
    unawaited(Get.to<void>(() => screen));
  }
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
        final shortcutsList = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        );
        await tester.ensureVisible(shortcutsList.first);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: shortcutsList.first,
            matching: find.text('Vitals'),
          ),
          findsOneWidget,
        );
        expect(find.text('AI Co-Pilot'), findsNothing);
        await tester.scrollUntilVisible(
          find.descendant(
            of: shortcutsList.first,
            matching: find.text('Earnings'),
          ),
          200,
          scrollable: shortcutsList.first,
        );
        expect(
          find.descendant(
            of: shortcutsList.first,
            matching: find.text('Chair Queue'),
          ),
          findsNothing,
        );
        expect(find.text('AI Co-Pilot'), findsNothing);

        // Switch to Schedule tab
        await tester.tap(find.text('Schedule').last);
        await tester.pumpAndSettle();
        expect(find.text('Doctor Appointments'), findsOneWidget);
        expect(find.text('Consultation Queue'), findsOneWidget);

        // Switch to Profile tab
        await tester.tap(find.text('Profile').last);
        await tester.pumpAndSettle();
        expect(find.text('Profile & Security'), findsOneWidget);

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

  testWidgets(
    'ClinicalOpsScreen lab_cases renders New Lab Case, 3D Scans, and Prep/Shade & AWB sheets cleanly',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const ClinicalOpsScreen(module: 'lab_cases'),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Lab Cases'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

      // 1. Open Add Cases sheet
      await tester.tap(find.text('Add Entry'));
      await tester.pumpAndSettle();
      expect(find.text('New Lab Case'), findsOneWidget);
      expect(find.text('CASE & PATIENT'), findsOneWidget);
      expect(find.text('PROSTHESIS & SHADE'), findsOneWidget);
      expect(find.text('LAB, DATES & WORKFLOW'), findsOneWidget);
      expect(find.text('Save Lab Case'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // 2. Open Detail -> 3D Scans (.STL)
      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      expect(find.text('3D Scans (.STL)'), findsOneWidget);
      expect(find.text('Prep/Shade & AWB'), findsOneWidget);

      await tester.tap(find.text('3D Scans (.STL)'));
      await tester.pumpAndSettle();
      expect(find.text('3D Scans & Lab Timeline'), findsOneWidget);
      expect(find.text('Scans & Files'), findsOneWidget);
      expect(find.text('Portal Updates'), findsOneWidget);
      expect(find.text('upper_arch_scan.stl'), findsOneWidget);
      expect(find.text('Attach 3D Scan / File'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // 3. Open Detail -> Prep/Shade & AWB
      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prep/Shade & AWB'));
      await tester.pumpAndSettle();
      expect(find.text('Prep/Shade & Courier AWB'), findsOneWidget);
      expect(find.text('CROWN PREP & PONTIC DESIGN'), findsOneWidget);
      expect(find.text('3-ZONE SHADE MAP (VITA)'), findsOneWidget);
      expect(find.text('COURIER & AWB TRACKING'), findsOneWidget);
      expect(find.text('Heavy Chamfer'), findsOneWidget);
      expect(find.text('Save Prep/Shade & AWB'), findsOneWidget);
    },
  );

  testWidgets(
    'ReferralsScreen renders summary stats, filters, referral detail sheet, and create modal in Pure Dark',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const ReferralsScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Inter-Branch Referrals'), findsOneWidget);
      expect(find.text('Cross-branch specialist handoffs'), findsOneWidget);
      expect(find.text('In Flow'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      expect(find.text('Referral Reason'), findsOneWidget);
      expect(find.text('Mark ACCEPTED'), findsWidgets);
      Navigator.pop(Get.context!);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Refer Patient'));
      await tester.pumpAndSettle();
      expect(find.text('Refer Patient to Specialist'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'InquiryScreen and InquirylistManagement render Doctor triage views & Date Range bottom sheet',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const InquiryScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Inquiries'), findsOneWidget);
      expect(find.text('Doctor Triage & Follow-Up'), findsOneWidget);
      expect(find.text('Sneha Iyer'), findsOneWidget);
      expect(find.text('Open Full Inquiry Queue'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await _pumpDoctorWidget(
        tester,
        screen: const InquirylistManagement(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Inquiry List'), findsOneWidget);
      expect(find.text('Doctor Inquiry Triage Queue'), findsOneWidget);
      expect(find.text('Sneha Iyer'), findsOneWidget);
      expect(find.text('Mark Reviewed'), findsNothing);

      await tester.tap(find.text('Sneha Iyer'));
      await tester.pumpAndSettle();
      expect(find.text('Mark Reviewed'), findsOneWidget);
      Navigator.of(tester.element(find.text('Mark Reviewed'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Filter Date Range'));
      await tester.pumpAndSettle();
      expect(find.text('Filter by Date Range'), findsOneWidget);
      expect(find.text('7 Days'), findsOneWidget);
      await tester.tap(find.text('7 Days'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'TeleDentistryScreen & WaitlistScreen render KPIs, search, chevrons, and enhanced modals for Doctors',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const TeleDentistryScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Tele-Dentistry & Recalls'), findsOneWidget);
      expect(find.text('Video triage rooms & recall alerts'), findsOneWidget);
      expect(find.text('Video Consults (1)'), findsOneWidget);
      expect(find.text('Post-Op & Recalls (1)'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);

      await tester.tap(find.text('New Video Consult'));
      await tester.pumpAndSettle();
      expect(find.text('Schedule Video Triage Room'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Post-Op & Recalls (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Meera Menon'), findsOneWidget);
      expect(find.text('Red Flags'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await _pumpDoctorWidget(
        tester,
        screen: const WaitlistScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Standby Waitlist'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Notify Slot'), findsOneWidget);
      expect(find.text('Mark Booked'), findsOneWidget);

      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      expect(find.text('Priority Tier'), findsOneWidget);
      Navigator.pop(Get.context!);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Join Waitlist'));
      await tester.pumpAndSettle();
      expect(find.text('Join Standby Waitlist'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'FlyingRosterScreen & SpecialtyVitalsScreen render enhanced Doctor cards, KPIs, and sheets',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const FlyingRosterScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Flying Roster & Attendance'), findsOneWidget);
      expect(find.text('Cross-branch shifts & attendance'), findsOneWidget);
      expect(find.text('Dr. Priya Nair'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);

      await tester.tap(find.text('Clock-In / Hours'));
      await tester.pumpAndSettle();
      expect(find.text('GPS Shift Clock'), findsOneWidget);
      expect(find.text('4.0h'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await _pumpDoctorWidget(
        tester,
        screen: const SpecialtyVitalsScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Vitals & Specialty Sheets'), findsOneWidget);
      expect(find.text('BP 148/92'), findsOneWidget);
      expect(find.text('SpO2 97%'), findsOneWidget);
      expect(find.text('LA 2.0 carpules'), findsOneWidget);
      expect(
        find.text('ALERT: Elevated BP — monitor prior to Epi'),
        findsOneWidget,
      );

      await tester.tap(find.text('Endo / Ortho / Implant'));
      await tester.pumpAndSettle();
      expect(find.text('Rotary Root Canal Sheet (#36)'), findsOneWidget);

      await tester.tap(find.text('Log Vitals / LA'));
      await tester.pumpAndSettle();
      expect(find.text('Record Pre-Op Vitals & LA Carpules'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ChairsideQueueScreen & WitteScannerScreen render KPIs, cards, detail sheets, and Pure Dark styling',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const ChairsideQueueScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Chairside Queue'), findsOneWidget);
      expect(find.text('All (1)'), findsOneWidget);
      expect(find.text('Waiting (1)'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Wait: 12m'), findsOneWidget);
      expect(find.text('Move to IN CHAIR'), findsOneWidget);

      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      expect(find.text('Clinician'), findsOneWidget);
      expect(find.text('Chair / Operatory'), findsWidgets);
      Navigator.pop(Get.context!);
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await _pumpDoctorWidget(
        tester,
        screen: const WitteScannerScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
      );

      expect(find.text('Witte Scanner'), findsOneWidget);
      expect(find.text('Clinic Alerts & Priority Triage'), findsOneWidget);
      expect(find.text('Signals'), findsOneWidget);
      expect(find.text('Unpaid Crown Balance'), findsOneWidget);
      expect(find.text('Send Reminder'), findsOneWidget);
      expect(find.text('Unpaid >5k'), findsOneWidget);
      expect(find.text('1-Click Only'), findsOneWidget);

      await tester.tap(find.text('Unpaid >5k'));
      await tester.pumpAndSettle();
      expect(find.text('Reset'), findsOneWidget);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(find.text('1 actionable finding(s) selected'), findsOneWidget);
      expect(find.text('Execute All'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Unpaid Crown Balance'));
      await tester.pumpAndSettle();
      expect(find.text('Risk Score'), findsOneWidget);
      expect(find.text('Estimated Impact'), findsOneWidget);
      Navigator.pop(Get.context!);
      await tester.pumpAndSettle();

      // Verify navigating from WitteScannerBottomDockBar with min_score: 70 does not throw
      unawaited(
        Get.to<void>(
          () => const WitteScannerScreen(),
          arguments: const {'min_score': 70, 'scope': 'revenue', 'days': 30},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Score ≥ 70'), findsOneWidget);
    },
  );

  testWidgets(
    'DoctorDashboard Consultation Timeline and DedicatedTimelineScreen render enhanced cards, stats, filters, and details in Pure Dark',
    (tester) async {
      await _pumpDoctorWidget(
        tester,
        screen: const DoctorDashboard(),
        theme: AppTheme.pureDarkTheme,
        enableTimeline: true,
        settle: false,
      );

      final timelineTitle = find.text('Consultation Timeline');
      await tester.dragUntilVisible(
        timelineTitle,
        find.byType(ListView).first,
        const Offset(0, -300),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(timelineTitle, findsOneWidget);
      expect(find.text('Full'), findsOneWidget);
      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.text('Completed (1)'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsWidgets);
      expect(find.text('Details'), findsWidgets);
      expect(find.text('Start'), findsWidgets);
      expect(find.text('Complete'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await _pumpDoctorWidget(
        tester,
        screen: const DedicatedTimelineScreen(),
        theme: AppTheme.pureDarkTheme,
        pushed: true,
        enableTimeline: true,
        settle: false,
      );

      expect(find.text('Clinical Timeline'), findsOneWidget);
      expect(find.text('Doctor consultation history'), findsOneWidget);
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.text('Completed (1)'), findsOneWidget);
      expect(find.text('Total'), findsNothing);
      expect(find.text('Done'), findsNothing);
      expect(find.text('Showing 2 of 2 events • Newest first'), findsOneWidget);

      await tester.tap(find.text('Active (1)'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Showing 1 of 1 events • Newest first'), findsOneWidget);

      await tester.tap(find.text('All (2)'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Details').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Date & Time'), findsOneWidget);
      Navigator.pop(Get.context!);
      await tester.pump(const Duration(milliseconds: 250));
    },
  );

  testWidgets(
    'WitteCopilotScreen renders enhanced clinical workspace, chat flow, intake Dx sheet, and history bottom sheet across themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await _pumpDoctorWidget(
          tester,
          screen: const WitteCopilotScreen(),
          theme: theme,
        );

        expect(find.text('AI Clinical Co-Pilot'), findsOneWidget);
        expect(find.text('Clinical Co-Pilot Workspace'), findsOneWidget);
        expect(find.text('Quick Clinical Commands'), findsOneWidget);
        expect(find.text('Symptom & CDT/ICD-10'), findsOneWidget);
        expect(find.text('History (4)'), findsOneWidget);

        // Open Clinical Intake & Differential Dx sheet
        await tester.tap(find.text('Symptom & CDT/ICD-10'));
        await tester.pumpAndSettle();
        expect(find.text('Clinical Intake & Differential Dx'), findsOneWidget);
        await tester.enterText(
          find.byType(TextField).last,
          'Throbbing lower molar pain',
        );
        await tester.tap(find.text('Extract & Suggest ICD-10 / CDT'));
        await tester.pumpAndSettle();
        expect(find.text('Acute Irreversible Pulpitis'), findsOneWidget);
        expect(find.text('Continue in Co-Pilot Chat'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        // Open History bottom sheet, search, clear, and load saved session
        await tester.tap(find.byTooltip('History & New Chat'));
        await tester.pumpAndSettle();
        expect(find.text('Conversation History'), findsOneWidget);
        expect(find.text('4 saved conversations'), findsOneWidget);
        expect(find.text('Pending Crown Lab Orders'), findsOneWidget);
        expect(find.textContaining('Gemini'), findsNothing);
        expect(find.textContaining('OpenAI'), findsNothing);

        await tester.enterText(find.byType(TextField).last, 'Crown');
        await tester.pumpAndSettle();
        expect(find.text('Today Schedule & Chair Load'), findsNothing);
        await tester.tap(find.byTooltip('Clear search'));
        await tester.pumpAndSettle();
        expect(find.text('Today Schedule & Chair Load'), findsOneWidget);

        await tester.tap(find.text('Today Schedule & Chair Load'));
        await tester.pumpAndSettle();
        expect(
          find.text('14 visits scheduled today across 3 operatories.'),
          findsOneWidget,
        );
        expect(find.text('Appointments'), findsOneWidget);

        // Verify New Chat bar resets back to command cards
        await tester.tap(find.text('New Chat'));
        await tester.pumpAndSettle();
        expect(find.text('Quick Clinical Commands'), findsOneWidget);

        // Send a prompt and verify rich formatted AI response UI (heading, KV box, bullet, table)
        await tester.tap(find.text('/today').first);
        await tester.pumpAndSettle();
        expect(find.text('Daily Clinic Summary'), findsOneWidget);
        expect(find.text('Confirmed Visits'), findsOneWidget);
        expect(find.text('₹12,500'), findsOneWidget);
        expect(find.byType(DataTable), findsOneWidget);
        expect(find.text('Chair Queue'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );
}
