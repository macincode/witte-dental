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
import 'package:witte_dental_pms/features/admin/presentation/pages/doctor_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/hospital_branches_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inquiries_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/inventory_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/pharmacy_screen.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/staff_screen.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/clinical_ops/presentation/pages/chairside_queue_screen.dart';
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

  final Rx<Map<String, dynamic>?> _hospital = Rx<Map<String, dynamic>?>(
    const {'id': 1, 'name': 'Witte Main Clinic'},
  );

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
            'ai_settings': {'gemini_api_key': 'AIza-test', 'gemini_model': 'gemini-3.8-flash'},
            'payment_settings': {'key_id': 'rzp_test_1', 'is_live': false, 'source': 'branch'},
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
              'stock_available': 42,
              'stock_in': 50,
              'stock_out': 8,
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
              {
                'treatment_procedure': 'Root Canal Molar',
                'cdt_code': 'D3330',
              },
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
          mode: theme.scaffoldBackgroundColor == AppTheme.pureDarkBackgroundColor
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

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const PharmacyScreen(),
        theme: AppTheme.lightTheme,
      );
      expect(find.text('Pharmacy'), findsOneWidget);
      expect(find.text('Amoxicillin 500mg'), findsOneWidget);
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
      expect(find.text('Chain Revenue'), findsOneWidget);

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

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpAdminScreen(
        tester,
        screen: const StaffScreen(),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Staff'), findsOneWidget);
      expect(find.textContaining('Arjun'), findsOneWidget);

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
}
