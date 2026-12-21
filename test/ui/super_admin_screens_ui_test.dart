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
import 'package:witte_dental_pms/features/clinical_ops/presentation/pages/clinical_ops_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/superadmin/presentation/pages/admin_notifications_screen.dart';
import 'package:witte_dental_pms/features/superadmin/presentation/pages/super_admin_dashboard_screen.dart';

class _StubSuperAdminAuthRepo extends AuthRepository {
  _StubSuperAdminAuthRepo()
    : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubSuperAdminAuthController extends AuthController {
  _StubSuperAdminAuthController() : super(_StubSuperAdminAuthRepo());

  final User _user = User.fromJson({
    'id': 1,
    'first_name': 'Platform',
    'surname': 'Owner',
    'email': 'superadmin@wittedental.test',
    'role_id': AppConstants.roleIdSuperAdmin,
    'hospital_id': 1,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  @override
  User? get currentUser => _user;

  @override
  bool get isSuperAdmin => true;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubSuperAdminThemeController extends ThemeController {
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

class _StubSuperAdminApiServices extends ApiServices {
  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.saasOverview) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'data': {
            'total_businesses': 12,
            'active_businesses': 10,
            'total_hospitals': 28,
            'total_users': 164,
          },
        },
      );
    }
    if (path == ApiEndpoints.saasBusinesses) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'businesses': [
            {
              'id': 101,
              'name': 'SmileCraft Clinics',
              'email': 'owner@smilecraft.test',
              'phone': '+91 9800112233',
              'status': 'active',
              'plan_name': 'Enterprise',
              'hospitals_count': 4,
              'created_at': '2026-08-12',
            },
            {
              'id': 102,
              'name': 'BrightBite Dental',
              'email': 'admin@brightbite.test',
              'phone': '+91 9800445566',
              'status': 'suspended',
              'plan_name': 'Starter',
              'hospitals_count': 1,
              'created_at': '2026-10-03',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.getSaasPlans) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'plans': [
            {
              'id': 1,
              'name': 'Enterprise Multi-Branch',
              'monthly_price': 9999,
              'max_hospitals': 15,
              'max_users': 120,
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.adminNotificationsUnread) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {'count': 1},
      );
    }
    if (path == ApiEndpoints.adminNotifications) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'notifications': [
            {
              'id': 501,
              'title': 'New Clinic Tenant Signup',
              'message': 'SmileCraft Clinics upgraded to Enterprise tier',
              'type': 'Billing',
              'is_read': false,
              'created_at': '2026-12-21 10:15',
            },
            {
              'id': 502,
              'title': 'Branch Quota Alert',
              'message': 'BrightBite Dental reached 100% seat usage',
              'type': 'Quota',
              'is_read': true,
              'created_at': '2026-12-20 18:05',
            },
          ],
        },
      );
    }
    if (path == ApiEndpoints.clinicalOpsAuditLogs) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 901,
              'category': 'settings',
              'action': 'Tenant Plan Upgraded',
              'actorName': 'Platform Owner',
              'createdAt': '2026-12-21T09:00:00',
              'status': 'Verified',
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
}

Future<void> _pumpSuperAdminScreen(
  WidgetTester tester, {
  required Widget screen,
  required ThemeData theme,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final themeCtrl = _StubSuperAdminThemeController();
  if (theme == AppTheme.pureDarkTheme) {
    themeCtrl.setThemeMode(AppThemeMode.pureDark);
  } else if (theme == AppTheme.darkTheme) {
    themeCtrl.setThemeMode(AppThemeMode.dark);
  }

  Get
    ..put<ThemeController>(themeCtrl)
    ..put<ApiServices>(_StubSuperAdminApiServices())
    ..put<AuthController>(_StubSuperAdminAuthController());

  await tester.pumpWidget(GetMaterialApp(theme: theme, home: screen));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(Get.reset);

  testWidgets(
    'SuperAdminDashboardScreen renders KPIs, Businesses filters, Subscription Plans, and detail sheets across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await _pumpSuperAdminScreen(
          tester,
          screen: const SuperAdminDashboardScreen(),
          theme: theme,
        );

        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.text('SaaS Platform Control'), findsOneWidget);
        expect(
          find.text('Multi-tenant clinics & subscription tiers'),
          findsOneWidget,
        );
        expect(find.byTooltip('Audit Logs'), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('Total Businesses'), findsOneWidget);
        expect(find.text('Active Tenants'), findsOneWidget);
        expect(find.text('Hospital Branches'), findsOneWidget);
        expect(find.text('Platform Users'), findsOneWidget);
        expect(find.text('Businesses (2)'), findsOneWidget);
        expect(find.text('Subscription Plans (1)'), findsOneWidget);
        expect(find.text('SmileCraft Clinics'), findsOneWidget);
        expect(find.text('BrightBite Dental'), findsOneWidget);

        await tester.ensureVisible(find.text('Suspended (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Suspended (1)'));
        await tester.pumpAndSettle();
        expect(find.text('BrightBite Dental'), findsOneWidget);
        expect(find.text('SmileCraft Clinics'), findsNothing);

        await tester.ensureVisible(find.text('All (2)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All (2)'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('SmileCraft Clinics'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('SmileCraft Clinics'));
        await tester.pumpAndSettle();
        expect(find.text('Suspend Tenant'), findsOneWidget);
        Navigator.pop(Get.context!);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Subscription Plans (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Enterprise Multi-Branch'), findsOneWidget);
        expect(find.text('₹9999/mo'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'AdminNotificationsScreen and Super Admin Audit Logs render cleanly across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await _pumpSuperAdminScreen(
          tester,
          screen: const AdminNotificationsScreen(),
          theme: theme,
        );

        expect(find.text('Platform Notifications'), findsOneWidget);
        expect(find.text('1 unread • 2 total'), findsOneWidget);
        expect(find.byTooltip('Mark all read'), findsOneWidget);
        expect(find.text('All (2)'), findsOneWidget);
        expect(find.text('Unread (1)'), findsOneWidget);
        expect(find.text('Read (1)'), findsOneWidget);
        expect(find.text('New Clinic Tenant Signup'), findsOneWidget);
        expect(find.text('Branch Quota Alert'), findsOneWidget);

        await tester.tap(find.text('Unread (1)'));
        await tester.pumpAndSettle();
        expect(find.text('New Clinic Tenant Signup'), findsOneWidget);
        expect(find.text('Branch Quota Alert'), findsNothing);

        await tester.tap(find.text('New Clinic Tenant Signup'));
        await tester.pumpAndSettle();
        expect(find.text('Notification Details'), findsOneWidget);
        expect(find.text('Mark as Read'), findsOneWidget);
        Navigator.pop(Get.context!);
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }

      await _pumpSuperAdminScreen(
        tester,
        screen: const ClinicalOpsScreen(module: 'audit_logs'),
        theme: AppTheme.pureDarkTheme,
      );
      expect(find.text('Audit Logs'), findsOneWidget);
      expect(find.text('Tenant Plan Upgraded'), findsOneWidget);
    },
  );
}
