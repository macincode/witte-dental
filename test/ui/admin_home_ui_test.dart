import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/admin_home_screen.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/admin_dashboard_response.dart';
import 'package:witte_dental_pms/features/dashboard/data/models/hospital_dashboard_response.dart';

class _MockAdminAuthRepository extends AuthRepository {
  _MockAdminAuthRepository({this.failAdminDashboard = false})
    : super(AuthApiService(ApiServices()), HiveService());

  final bool failAdminDashboard;

  @override
  bool isLoggedIn() => true;

  @override
  Future<void> saveTenantContext({
    List<dynamic>? businesses,
    dynamic currentBusiness,
    dynamic currentHospital,
    List<dynamic>? membersList,
    Map<String, dynamic>? selectedMember,
  }) async {}

  @override
  Future<AdminDashboardResponse> getAdminDashboard(String businessId) async {
    if (failAdminDashboard) {
      throw Exception('Network error');
    }
    return AdminDashboardResponse.fromJson({
      'success': true,
      'data': {
        'business': {
          'id': 1,
          'name': 'Witte Dental Group',
          'business_type': 'dental_chain',
          'owner_name': 'Dr. Karthik Rao',
          'subscription': {
            'status': 'active',
            'current_period_end': '2027-06-30T00:00:00Z',
            'plan': {
              'id': 1,
              'name': 'Enterprise Pro',
              'slug': 'enterprise-pro',
              'description': 'Multi-branch dental suite',
              'price': '4999',
              'billing_cycle': 'monthly',
              'features': ['multi_branch', 'ai_copilot'],
              'limits': {'hospitals': 10},
              'is_active': true,
            },
          },
          'hospitals': [],
        },
        'stats': {
          'total_hospitals': 2,
          'total_patients': 1420,
          'total_staff': 34,
          'appointments_today': 28,
        },
        'hospitals': [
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
        ],
      },
    });
  }

  @override
  Future<HospitalDashboardResponse> getHospitalDashboard(
    int hospitalId, {
    String? month,
  }) async {
    return HospitalDashboardResponse.fromJson({
      'status': true,
      'message': 'OK',
      'data': {
        'hospital_id': '$hospitalId',
        'stats': {
          'total_patients': 850,
          'today_appointments': 18,
          'monthly_revenue': 245000,
          'monthly_appointments': 312,
          'active_staff': 18,
          'pending_appointments': 6,
          'completed_treatments': 270,
          'lifetime_patients': 3200,
          'lifetime_appointments': 12400,
          'lifetime_revenue': 4850000,
          'trends': {},
        },
        'today_appointments': [],
        'upcoming_appointments': [],
        'recent_activities': [],
        'calendar_data': {'appointments_by_date': {}},
        'revenue_chart': {},
        'quick_stats': {},
        'top_treatments': [
          {'name': 'Root Canal Therapy', 'count': 42, 'revenue': 126000},
          {'name': 'Ceramic Crown', 'count': 28, 'revenue': 98000},
        ],
        'doctor_performance': [],
        'patient_retention': {
          'retention_rate': 78,
          'new_patients_this_month': 45,
          'returning_patients': 160,
        },
        'payment_stats': {
          'collected_this_month': 210000,
          'pending_payments': 35000,
          'collection_rate': 86,
        },
        'peak_hours': [],
        'delay_stats': {'on_time_percentage': 92},
        'enterprise_pulse': {
          'revenue_mix': {
            'clinic': 185000,
            'pharmacy': 35000,
            'membership': 25000,
            'emi': 0,
          },
          'membership_summary': {
            'active_memberships': 64,
            'expiring_soon_30d': 5,
          },
          'loyalty_summary': {'wallet_credit_liability': 18000},
          'ops_pulse': {
            'chairside_waiting': 4,
            'chairside_in_chair': 3,
            'waitlist_waiting': 2,
            'tele_scheduled_today': 5,
            'post_op_red_flags': 1,
          },
          'compliance_finance': {
            'cash_shift_status': 'open',
            'ot_scheduled_today': 1,
            'biomedical_due_soon': 1,
            'fefo_expiring_30d': 3,
          },
        },
        'meta': {},
      },
    });
  }

  @override
  Future<Map<String, dynamic>> switchHospital(int hospitalId) async {
    return {
      'status': true,
      'data': {
        'hospital': {'id': hospitalId, 'name': 'Witte Anna Nagar'},
      },
    };
  }
}

class _TestAdminAuthController extends AuthController {
  _TestAdminAuthController(super.authRepository);

  final User _mockUser = User.fromJson({
    'id': 1,
    'first_name': 'Dr. Karthik',
    'surname': 'Rao',
    'email': 'admin@wittedental.test',
    'role_id': AppConstants.roleIdAdmin,
    'hospital_id': 1,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  final Rx<Map<String, dynamic>?> _mockHospital = Rx<Map<String, dynamic>?>(
    const {'id': 1, 'name': 'Witte Main Clinic'},
  );

  @override
  User? get currentUser => _mockUser;

  @override
  bool get isOwner => true;

  @override
  bool get isAdmin => true;

  @override
  int? get activeHospitalId =>
      int.tryParse(_mockHospital.value?['id']?.toString() ?? '1');

  @override
  Map<String, dynamic>? get currentHospital => _mockHospital.value;

  @override
  Future<void> refreshBranchLocalization() async {}

  @override
  Future<bool> switchHospital(Map<String, dynamic> hospital) async {
    _mockHospital.value = Map<String, dynamic>.from(hospital);
    hospitalSwitchVersion.value++;
    return true;
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> pumpAdminHome(
    WidgetTester tester, {
    required Size size,
    required ThemeData theme,
    bool failDashboard = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get
      ..put<ApiServices>(ApiServices())
      ..put<AuthController>(
        _TestAdminAuthController(
          _MockAdminAuthRepository(failAdminDashboard: failDashboard),
        ),
      );

    await tester.pumpWidget(
      GetMaterialApp(theme: theme, home: const AdminHomeScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'AdminHomeScreen renders cleanly across light, dark, and pure dark themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpAdminHome(tester, size: const Size(360, 640), theme: theme);

        expect(find.text('Admin Dashboard'), findsOneWidget);
        expect(find.byTooltip('Open menu'), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsNothing);
        expect(find.byTooltip('Ask AI'), findsOneWidget);
        expect(
          tester
              .widget<FloatingActionButton>(find.byType(FloatingActionButton))
              .shape,
          const CircleBorder(),
        );
        expect(find.text('Ask AI'), findsNothing);
        expect(find.byIcon(Icons.logout_rounded), findsNothing);
        expect(find.text('Witte Dental Group'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Quick Actions'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Quick Actions'), findsOneWidget);
        expect(find.text('Queue'), findsOneWidget);
        expect(find.text('Inquiries'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('1420'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('1420'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'AdminHomeScreen adapts KPI and branch insights on wide viewports and opens branch switcher',
    (tester) async {
      await pumpAdminHome(
        tester,
        size: const Size(960, 800),
        theme: AppTheme.lightTheme,
      );

      expect(find.text('OWNER'), findsOneWidget);
      expect(find.text('Witte Main Clinic'), findsWidgets);
      expect(find.text('Switch'), findsOneWidget);

      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();

      expect(find.text('Switch Active Branch'), findsOneWidget);
      expect(find.text('Witte Anna Nagar'), findsWidgets);

      await tester.tap(find.text('Witte Anna Nagar').last);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('Revenue Stream Mix'), findsOneWidget);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(
        find.text('1 Post-Op Red Flag(s) require tele-care review'),
        findsOneWidget,
      );
      expect(find.text('Root Canal Therapy'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('AdminHomeScreen shows error state when dashboard load fails', (
    tester,
  ) async {
    await pumpAdminHome(
      tester,
      size: const Size(390, 844),
      theme: AppTheme.darkTheme,
      failDashboard: true,
    );

    expect(find.text('Unable to load dashboard'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
