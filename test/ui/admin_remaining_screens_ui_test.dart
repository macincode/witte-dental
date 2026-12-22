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
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_settings_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/doctor_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/doctor_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/hospital_branches_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inquiries_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventory_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventory_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacy_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacy_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_list_management.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_screen.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/clinical_ops/presentation/pages/chairside_queue_screen.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/presentation/screens/hospital_dashboard_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/coding_fee_books_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/flying_roster_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/hq_command_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/referrals_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/specialty_vitals_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/supply_chain_screen.dart';
import 'package:witte_dental_pms/features/phase2/presentation/pages/witte_scanner_screen.dart';
import 'package:witte_dental_pms/features/settings/business_profile_screen.dart';
import 'package:witte_dental_pms/features/shared/screens/dedicated_timeline_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class _StubAdminAuthRepo extends AuthRepository {
  _StubAdminAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubAdminAuthController extends AuthController {
  _StubAdminAuthController() : super(_StubAdminAuthRepo());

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
  bool get isSuperAdmin => false;

  @override
  int? get activeHospitalId => 1;

  final Rx<Map<String, dynamic>?> _hospital = Rx<Map<String, dynamic>?>(const {
    'id': 1,
    'name': 'Witte Main Clinic',
  });

  @override
  Map<String, dynamic>? get currentHospital => _hospital.value;

  @override
  List<Map<String, dynamic>> get availableHospitals => const [
    {
      'id': 1,
      'name': 'Witte Main Clinic',
      'code': 'WMC-01',
      'is_main': true,
      'address': {'city': 'Chennai', 'state': 'TN'},
    },
    {
      'id': 2,
      'name': 'Witte Anna Nagar',
      'code': 'WAN-02',
      'is_main': false,
      'address': {'city': 'Chennai', 'state': 'TN'},
    },
  ];

  @override
  bool hasModuleAccess(String module) => true;

  @override
  Future<void> refreshBranchLocalization() async {}

  @override
  Future<HospitalDashboardResponse> loadHospitalDashboard(
    int hospitalId, {
    String? month,
  }) async {
    return HospitalDashboardResponse.fromJson({
      'status': true,
      'message': 'OK',
      'data': {
        'hospital_id': hospitalId.toString(),
        'stats': {
          'total_patients': 240,
          'today_appointments': 14,
          'monthly_revenue': 185000,
          'monthly_appointments': 180,
          'active_staff': 12,
          'pending_appointments': 5,
          'completed_treatments': 120,
          'lifetime_patients': 1420,
          'lifetime_appointments': 3900,
          'lifetime_revenue': 4850000,
          'trends': {
            'patients': {'direction': 'up', 'percentage': 12},
            'revenue': {'direction': 'up', 'percentage': 18},
            'appointments': {'direction': 'up', 'percentage': 9},
          },
        },
        'today_appointments': [
          {
            'patient_name': 'Meera Nair',
            'doctor_name': 'Karthik Rao',
            'treatment': 'Root Canal',
            'appointment_date': '2026-12-21',
            'appointment_time': '10:30 AM',
            'status': 'confirmed',
          },
        ],
        'upcoming_appointments': [
          {
            'patient_name': 'Rohan Iyer',
            'doctor_name': 'Karthik Rao',
            'treatment': 'Aligner Check',
            'appointment_date': '2026-12-22',
            'appointment_time': '11:00 AM',
            'status': 'scheduled',
          },
        ],
        'recent_activities': [
          {'message': 'Invoice #INV-204 paid', 'time': '5m ago'},
        ],
        'calendar_data': {'current_month': month ?? '2026-12'},
        'revenue_chart': {
          'total_revenue': 640000,
          'growth_percentage': 14.5,
          'monthly_data': [
            {'month': 'Oct', 'revenue': 190000},
            {'month': 'Nov', 'revenue': 210000},
            {'month': 'Dec', 'revenue': 240000},
          ],
        },
        'quick_stats': {
          'popular_treatments': [
            {'name': 'Scaling & Polishing', 'count': 42, 'percentage': 32},
          ],
          'patient_demographics': {
            'gender_distribution': {
              'male': {'count': 110, 'percentage': 45.8},
              'female': {'count': 130, 'percentage': 54.2},
            },
            'age_groups': [
              {'range': '25-40', 'count': 120, 'percentage': 50.0},
            ],
          },
        },
        'top_treatments': [
          {'name': 'Root Canal', 'count': 34, 'revenue': 170000},
        ],
        'doctor_performance': [
          {
            'name': 'Dr. Karthik Rao',
            'rating': 4.9,
            'patients_treated': 96,
            'revenue': 240000,
          },
        ],
        'patient_retention': {
          'retention_rate': 78,
          'new_patients_this_month': 28,
          'returning_patients': 94,
        },
        'payment_stats': {
          'collection_rate': 91,
          'collected_this_month': 185000,
          'pending_payments': 18000,
        },
        'peak_hours': [
          {'time': '10-12 PM', 'appointments': 48},
        ],
        'delay_stats': {'on_time_percentage': 92},
        'enterprise_pulse': {
          'clinic_revenue_month': 140000,
          'pharmacy_revenue_month': 30000,
          'membership_revenue_month': 15000,
          'emi_revenue_month': 0,
          'chairside_waiting': 3,
          'chairside_seated': 2,
          'waitlist_waiting': 4,
          'tele_today': 2,
          'active_memberships': 48,
          'cash_shift_status': 'open',
          'expected_drawer_cash': 18500,
          'crm_active_leads': 19,
          'nps_score': 94,
          'crm_overdue_sla': 1,
          'nps_open_tickets': 2,
          'ot_today': 1,
          'fefo_expiring_30d': 3,
          'biomedical_due_soon': 1,
          'pending_refills': 5,
        },
      },
    });
  }
}

class _StubAdminSecurityService extends SecurityService {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  void onClose() {}

  @override
  bool get biometricEnabled => false;

  @override
  String get biometricLabel => 'Fingerprint Unlock';

  @override
  bool get screenshotRestricted => false;

  @override
  int get idleTimeoutMinutes => 15;
}

class _StubAdminThemeController extends ThemeController {
  _StubAdminThemeController({required AppThemeMode mode}) : _mode = mode.obs;

  final Rx<AppThemeMode> _mode;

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

class _StubAdminApiServices extends ApiServices {
  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.getHospitalSettings) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'notification_settings': {
              'appointment_reminders': true,
              'welcome_messages': true,
              'report_notifications': true,
              'payment_confirmations': true,
            },
            'ai_settings': {
              'gemini_api_key': 'AIza-test',
              'gemini_model': 'gemini-3.8-flash',
            },
            'payment_settings': {
              'key_id': 'rzp_test_1',
              'is_live': false,
              'source': 'branch',
            },
          },
        },
      );
    }
    if (path == ApiEndpoints.getInventoryList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'material_name': 'Nitrile Gloves',
              'category_name': 'Consumables',
              'make': 'MedPro',
              'stock_available': 42,
              'stock_in': 50,
              'stock_out': 8,
              'condition_status': 'Good',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.getPharmacyList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'name': 'Amoxicillin 500mg',
              'category_name': 'Antibiotics',
              'price': 120,
              'available_stock': 80,
              'status': 1,
            },
          ],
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
                'id': 10,
                'patient_name': 'Aarav Kumar',
                'queue_stage': 'waiting',
                'treatment_name': 'Crown Prep',
                'doctor_name': 'Dr. Priya',
                'appointment_time': '11:00 AM',
                'wait_minutes': 8,
              },
            ],
            'operatories': [
              {'id': 1, 'name': 'Chair 1 (Operatory A)'},
            ],
          },
        },
      );
    }
    if (path == ApiEndpoints.hqCommandOverview) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'totals': {
              'revenue_collected': 125000,
              'revenue_due': 8500,
              'collection_rate': 93,
              'branches_count': 2,
              'appointments_completed': 40,
              'appointments_total': 44,
              'referrals_pending': 3,
              'doctor_credential_alerts': 1,
              'expiring_batches_30d': 2,
            },
            'branches': [
              {
                'id': 1,
                'name': 'Witte Main Clinic',
                'code': 'WMC-01',
                'collection_rate': 95,
                'revenue_collected': 85000,
                'revenue_due': 4000,
                'appointments_completed': 28,
                'appointments_total': 30,
                'sterilization_compliance_pct': 100,
                'doctor_credential_alerts': 0,
                'expiring_batches_30d': 0,
                'lab_turnaround_pct': 100,
              },
            ],
          },
        },
      );
    }
    if (path == '${ApiEndpoints.codingFeeBooks}/overview') {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'codes': [
              {
                'code': 'D2391',
                'code_system': 'CDT',
                'title': 'Resin Composite 1-Surface',
                'category': 'Restorative',
                'default_fee': 1800,
                'gst_exempt': 1,
              },
            ],
            'fee_books': [
              {
                'name': 'Standard Tariff 2026',
                'tier_type': 'standard',
                'discount_pct': 0,
                'items': [],
              },
            ],
            'procedures': [
              {'treatment_procedure': 'Root Canal Molar', 'cdt_code': 'D3330'},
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
          'summary': {'total': 1, 'critical': 1, 'total_value': 4500},
          'items': [
            {
              'scan_id': 'S1',
              'title': 'Unpaid Crown Balance',
              'priority': 'high',
              'score': 92,
              'category': 'revenue',
              'subtitle': 'Patient Aarav Kumar',
              'estimated_value': 4500,
            },
          ],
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
              'id': 1,
              'first_name': 'Priya',
              'surname': 'Menon',
              'department_name': 'Endodontics',
              'qualification': 'MDS',
              'specialist': 'Root Canal',
              'employee_number': 'DOC-101',
              'phone': '9876543210',
              'status': 1,
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.getStaffList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'first_name': 'Arjun',
              'surname': 'Nair',
              'staff_category': 'Front Desk',
              'employee_number': 'STF-201',
              'phone': '9876511122',
              'email': 'arjun@wittedental.test',
              'status': 1,
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.getBusinessProfile) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'name': 'Witte Dental Group',
            'email': 'hq@wittedental.test',
            'phone': '9876543210',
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
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    if (path == ApiEndpoints.getEnquiryList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'notifications': [
            {
              'id': 1,
              'first_name': 'Sneha',
              'surname': 'Iyer',
              'phone': '9876501234',
              'enquiry': 'Need braces consultation slot this weekend',
              'admin_status': 'waiting',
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

  Future<void> pumpAdminScreen(
    WidgetTester tester, {
    required Widget screen,
    required ThemeData theme,
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get
      ..put<ApiServices>(_StubAdminApiServices())
      ..put<AuthController>(_StubAdminAuthController())
      ..put<SecurityService>(_StubAdminSecurityService())
      ..put<ThemeController>(
        _StubAdminThemeController(
          mode:
              theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor
              ? AppThemeMode.pureDark
              : theme.brightness == Brightness.dark
              ? AppThemeMode.dark
              : AppThemeMode.light,
        ),
      );

    await tester.pumpWidget(GetMaterialApp(theme: theme, home: screen));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  testWidgets(
    'AdminSettingsScreen and HospitalBranchesScreen render modern Pure Dark and Light UI',
    (tester) async {
      for (final theme in [AppTheme.lightTheme, AppTheme.pureDarkTheme]) {
        await pumpAdminScreen(
          tester,
          screen: const AdminSettingsScreen(),
          theme: theme,
        );
        expect(find.byType(HospitalBottomNavBar), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsNothing);
        expect(find.text('Hospital Settings'), findsOneWidget);
        expect(find.text('AI Clinical Summary (Gemini)'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpAdminScreen(
          tester,
          screen: const HospitalBranchesScreen(),
          theme: theme,
        );
        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsNothing);
        expect(find.text('Witte Main Clinic'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'InquiryScreen, InventoryScreen, and PharmacyScreen render consistent AppBar and cards',
    (tester) async {
      await pumpAdminScreen(
        tester,
        screen: const InquiryScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Inquiries'), findsOneWidget);
      expect(find.text('Sneha Iyer'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const InventoryScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Inventory'), findsOneWidget);
      expect(find.text('Nitrile Gloves'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
      expect(find.byIcon(Icons.list_alt_rounded), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const PharmacyScreen(),
        theme: AppTheme.lightTheme,
      );
      expect(find.text('Pharmacy'), findsOneWidget);
      expect(find.text('Amoxicillin 500mg'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
      expect(find.byIcon(Icons.list_alt_rounded), findsNothing);
    },
  );

  testWidgets(
    'HqCommandScreen, ChairsideQueueScreen, SupplyChainScreen, and CodingFeeBooksScreen render cleanly',
    (tester) async {
      await pumpAdminScreen(
        tester,
        screen: const HqCommandScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('HQ Command Center'), findsOneWidget);
      expect(find.text('Executive Chain Scorecard'), findsOneWidget);
      expect(find.text('Chain Revenue'), findsOneWidget);
      expect(find.text('40/44'), findsOneWidget);
      expect(find.text('7 Days'), findsOneWidget);

      await tester.tap(find.text('Date Range'));
      await tester.pumpAndSettle();
      expect(find.text('Select Reporting Range'), findsOneWidget);
      expect(find.text('From Date'), findsOneWidget);
      expect(find.text('To Date'), findsOneWidget);
      expect(find.text('Full Calendar'), findsOneWidget);
      await tester.tap(find.text('7 Days').last);
      await tester.pumpAndSettle();
      expect(find.text('7 days'), findsOneWidget);
      await tester.tap(find.text('Apply Range'));
      await tester.pumpAndSettle();
      expect(find.text('Select Reporting Range'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Branch Operational Scorecard'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('Branch Operational Scorecard'), findsOneWidget);
      expect(find.text('Witte Main Clinic'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const ChairsideQueueScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Chairside Queue'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const SupplyChainScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Supply Chain & FEFO'), findsOneWidget);
      expect(find.byType(HospitalEmptyState), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const CodingFeeBooksScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Coding & Fee Books'), findsOneWidget);
      expect(find.text('D2391 · Resin Composite 1-Surface'), findsOneWidget);
    },
  );

  testWidgets(
    'DoctorScreen, StaffScreen, BusinessProfileScreen, and DedicatedTimelineScreen render cleanly',
    (tester) async {
      await pumpAdminScreen(
        tester,
        screen: const DoctorScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Doctors'), findsOneWidget);
      expect(find.textContaining('Priya'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
      expect(find.byIcon(Icons.list_alt_rounded), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const StaffScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Staff'), findsOneWidget);
      expect(find.textContaining('Arjun'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
      expect(find.byIcon(Icons.list_alt_rounded), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const BusinessProfileScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.byType(AppLogoDrawerButton), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const DedicatedTimelineScreen(),
        theme: AppTheme.pureDarkTheme,
        settle: false,
      );
      expect(find.byType(AppBarActionButton), findsWidgets);
    },
  );

  testWidgets(
    'ReferralsScreen, FlyingRosterScreen, SpecialtyVitalsScreen, and WitteScannerScreen render cleanly',
    (tester) async {
      await pumpAdminScreen(
        tester,
        screen: const ReferralsScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Inter-Branch Referrals'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const FlyingRosterScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Flying Roster & Attendance'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const SpecialtyVitalsScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Vitals & Specialty Sheets'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const WitteScannerScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Witte Scanner'), findsOneWidget);
      expect(find.text('Unpaid Crown Balance'), findsOneWidget);
    },
  );

  testWidgets(
    'DoctorlistManagement, StafflistManagement, and InventorylistManagement render cohesive cards and filters across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpAdminScreen(
          tester,
          screen: const DoctorlistManagement(),
          theme: theme,
        );
        expect(find.text('Doctor List'), findsOneWidget);
        expect(find.textContaining('Priya Menon'), findsOneWidget);
        expect(find.text('Endodontics'), findsOneWidget);
        expect(find.text('DOC-101'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
        expect(find.text('View'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpAdminScreen(
          tester,
          screen: const StafflistManagement(),
          theme: theme,
        );
        expect(find.text('Staff List'), findsOneWidget);
        expect(find.text('Arjun Nair'), findsOneWidget);
        expect(find.text('Front Desk • STF-201'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
        expect(find.text('View'), findsNothing);
        expect(find.text('Edit'), findsNothing);
        expect(find.text('Delete'), findsNothing);

        await tester.tap(find.text('Arjun Nair'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Staff'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Filter by Role Category'), findsOneWidget);
        expect(find.text('Front Desk'), findsOneWidget);
        await tester.tap(find.text('Front Desk'));
        await tester.pumpAndSettle();
        expect(find.text('Arjun Nair'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpAdminScreen(
          tester,
          screen: const InventorylistManagement(),
          theme: theme,
        );
        expect(find.text('Inventory List'), findsOneWidget);
        expect(find.text('Nitrile Gloves'), findsOneWidget);
        expect(find.text('Consumables • MedPro'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
        expect(find.text('Update Stock'), findsNothing);
        expect(find.text('Delete'), findsNothing);

        await tester.tap(find.text('Nitrile Gloves'));
        await tester.pumpAndSettle();
        expect(find.text('Update Stock'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Filter by Stock Level'), findsOneWidget);
        expect(find.text('In Stock (> 10 units)'), findsOneWidget);
        await tester.tap(find.text('In Stock (> 10 units)'));
        await tester.pumpAndSettle();
        expect(find.text('Nitrile Gloves'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpAdminScreen(
          tester,
          screen: const PharmacylistManagement(),
          theme: theme,
        );
        expect(find.text('All Medicines List'), findsOneWidget);
        expect(find.text('Amoxicillin 500mg'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
        expect(find.byIcon(Icons.edit_rounded), findsNothing);
        expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);

        await tester.tap(find.text('Amoxicillin 500mg'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Medicine'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.tune_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Filter by Stock Level'), findsOneWidget);
        await tester.tap(find.text('In Stock (> 10 units)'));
        await tester.pumpAndSettle();
        expect(find.text('Amoxicillin 500mg'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'Enhanced Add Doctor, Staff, Inventory, and Medicine bottom sheets render cleanly',
    (tester) async {
      await pumpAdminScreen(
        tester,
        screen: const DoctorlistManagement(),
        theme: AppTheme.pureDarkTheme,
      );
      await tester.tap(find.byTooltip('Add Doctor'));
      await tester.pumpAndSettle();
      expect(find.text('Basic Information'), findsOneWidget);
      expect(find.text('Clinical Practice & Fees'), findsOneWidget);
      expect(find.text('Account Security'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const StafflistManagement(),
        theme: AppTheme.lightTheme,
      );
      await tester.tap(find.byTooltip('Add Staff'));
      await tester.pumpAndSettle();
      expect(find.text('Add Staff Member'), findsOneWidget);
      expect(find.text('Personal Details'), findsOneWidget);
      expect(find.text('Role & Credentials'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const InventorylistManagement(),
        theme: AppTheme.pureDarkTheme,
      );
      await tester.tap(find.byTooltip('Add Item'));
      await tester.pumpAndSettle();
      expect(find.text('Add Inventory Item'), findsOneWidget);
      expect(find.text('Stock Ledger & Condition'), findsOneWidget);
      expect(find.textContaining('Net Available:'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const PharmacylistManagement(),
        theme: AppTheme.pureDarkTheme,
      );
      await tester.tap(find.byTooltip('Add Medicine'));
      await tester.pumpAndSettle();
      expect(find.text('Medicine & Pricing Details'), findsOneWidget);
      expect(find.textContaining('Formulary Stock:'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Navigating from DoctorScreen to DoctorlistManagement does not trigger Obx setState during build',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Get
        ..put<ApiServices>(_StubAdminApiServices())
        ..put<AuthController>(_StubAdminAuthController())
        ..put<ThemeController>(
          _StubAdminThemeController(mode: AppThemeMode.light),
        );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const DoctorScreen(),
          getPages: [
            GetPage(
              name: AppConstants.doctorListManagement,
              page: () => const DoctorlistManagement(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Doctors'), findsOneWidget);

      await tester.tap(find.text('View All').first);
      await tester.pumpAndSettle();
      expect(find.text('Doctor List'), findsOneWidget);
      expect(find.textContaining('Priya Menon'), findsOneWidget);
    },
  );

  testWidgets(
    'CodingFeeBooksScreen and BusinessProfileScreen render enhanced UI across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpAdminScreen(
          tester,
          screen: const CodingFeeBooksScreen(),
          theme: theme,
        );
        expect(find.text('Coding & Fee Books'), findsOneWidget);
        expect(find.text('All Systems'), findsOneWidget);
        expect(find.text('D2391 · Resin Composite 1-Surface'), findsOneWidget);
        expect(find.text('GST Exempt 0%'), findsOneWidget);

        await tester.tap(find.text('D2391 · Resin Composite 1-Surface'));
        await tester.pumpAndSettle();
        expect(find.text('Coding System'), findsOneWidget);
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Fee Books'));
        await tester.pumpAndSettle();
        expect(find.text('Standard Tariff 2026'), findsOneWidget);

        await tester.tap(find.text('Mapping'));
        await tester.pumpAndSettle();
        expect(find.text('Root Canal Molar'), findsOneWidget);
        expect(find.text('D3330'), findsOneWidget);

        await tester.tap(find.text('Root Canal Molar'));
        await tester.pumpAndSettle();
        expect(find.text('Map Clinical Codes'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('New Fee Book'));
        await tester.pumpAndSettle();
        expect(find.text('New Multi-Tier Fee Book'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpAdminScreen(
          tester,
          screen: const BusinessProfileScreen(),
          theme: theme,
        );
        expect(find.text('Business Profile'), findsOneWidget);
        expect(find.text('Clinic Identity, Address & Tax IDs'), findsOneWidget);
        expect(find.text('Witte Dental Group'), findsWidgets);
        expect(find.text('Business & Contact Details'), findsOneWidget);
        expect(find.text('Address & Coordinates'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Save Business Profile'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Tax & Registration'), findsOneWidget);
        expect(find.text('Save Business Profile'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'HospitalBranchesScreen and HospitalDashboardScreen render enhanced UI across Light Dark and Pure Dark',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpAdminScreen(
          tester,
          screen: const HospitalBranchesScreen(),
          theme: theme,
        );
        expect(find.text('Hospital Branches'), findsOneWidget);
        expect(find.text('CURRENT WORKSPACE'), findsOneWidget);
        expect(find.text('Witte Main Clinic'), findsOneWidget);
        expect(find.text('Witte Anna Nagar'), findsOneWidget);

        await tester.tap(find.text('Main'));
        await tester.pumpAndSettle();
        expect(find.text('Witte Main Clinic'), findsOneWidget);
        expect(find.text('Witte Anna Nagar'), findsNothing);

        await tester.enterText(find.byType(TextField), 'NonexistentBranch');
        await tester.pumpAndSettle();
        expect(find.text('No hospital branches found'), findsOneWidget);
        await tester.tap(find.text('Clear Filters'));
        await tester.pumpAndSettle();
        expect(find.text('Witte Anna Nagar'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();

        await pumpAdminScreen(
          tester,
          screen: const HospitalDashboardScreen(
            hospitalId: 1,
            hospitalName: 'Witte Main Clinic',
          ),
          theme: theme,
        );
        expect(find.text('Witte Main Clinic'), findsWidgets);
        expect(find.text('Branch analytics & operations'), findsOneWidget);
        expect(find.text('HOSPITAL DASHBOARD'), findsOneWidget);
        expect(find.text('Lifetime Practice Overview'), findsOneWidget);
        expect(find.text('Performance Trends'), findsOneWidget);

        await tester.tap(find.byTooltip('Calendar & Schedule'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Branch Schedule'), findsOneWidget);
        expect(find.text('All Visits'), findsWidgets);
        Navigator.of(tester.element(find.text('All Visits').last)).pop();
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Meera Nair'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Meera Nair'), findsWidgets);

        await tester.scrollUntilVisible(
          find.text('Revenue Streams (This Month)'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Revenue Streams (This Month)'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );
}
