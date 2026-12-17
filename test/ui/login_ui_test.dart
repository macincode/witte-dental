import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/admin_login_response.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/auth/presentation/pages/login_page.dart';

class _MockAuthRepository extends AuthRepository {
  _MockAuthRepository() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => false;

  @override
  Future<Map<String, dynamic>> checkPatientMobile(String phone) async {
    if (phone == '0000000000') {
      return {'status': false, 'message': 'Mobile number not registered'};
    }
    return {
      'status': true,
      'members_list': [
        {
          'id': 101,
          'first_name': 'Aarav',
          'surname': 'Kumar',
          'global_patient_id': 'UHID-2026-001',
          'relation': 'Self',
        },
        {
          'id': 102,
          'first_name': 'Meera',
          'surname': 'Kumar',
          'global_patient_id': 'UHID-2026-002',
          'relation': 'Spouse',
        },
      ],
    };
  }

  @override
  Future<AdminLoginResponse> enhancedLogin(
    String identifier,
    String password, {
    int? memberId,
    bool persist = true,
  }) async {
    return AdminLoginResponse(status: false, message: 'Invalid credentials');
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> pumpLogin(
    WidgetTester tester, {
    required Size size,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get.put<AuthController>(AuthController(_MockAuthRepository()));

    await tester.pumpWidget(
      GetMaterialApp(theme: theme, home: const LoginPage()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'LoginPage renders cleanly across light, dark, and pure dark themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpLogin(tester, size: const Size(360, 640), theme: theme);
        expect(find.text('Witte Dental'), findsOneWidget);
        expect(find.text('Welcome Back'), findsOneWidget);
        expect(find.text('Staff / Doctor / Admin'), findsOneWidget);
        expect(find.text('Clinic operations'), findsOneWidget);
        expect(find.text('Patient Portal'), findsOneWidget);
        expect(find.text('Family & records'), findsOneWidget);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(
          find.text('Encrypted clinic access • Need help? Contact clinic desk'),
          findsOneWidget,
        );
        Get.reset();
      }
    },
  );

  testWidgets(
    'LoginPage renders desktop split layout cleanly at wide viewport',
    (tester) async {
      await pumpLogin(
        tester,
        size: const Size(1024, 768),
        theme: AppTheme.lightTheme,
      );

      expect(find.text('Witte Dental'), findsOneWidget);
      expect(find.text('Role-Based Clinical Workspace'), findsOneWidget);
      expect(find.text('Unified Family Patient Portal'), findsOneWidget);
      expect(find.text('Multi-Branch Real-Time Sync'), findsOneWidget);
      expect(find.text('Welcome Back'), findsOneWidget);
    },
  );

  testWidgets(
    'LoginPage toggles password visibility, shows/dismisses errors, and handles member picker',
    (tester) async {
      await pumpLogin(
        tester,
        size: const Size(390, 844),
        theme: AppTheme.darkTheme,
      );

      // Password visibility toggle
      expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_rounded));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

      // Switch to Patient Portal
      await tester.tap(find.text('Patient Portal'));
      await tester.pumpAndSettle();
      expect(find.text('Patient Sign In'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);

      // Unknown number triggers dismissible error banner
      await tester.enterText(find.byType(TextField).first, '0000000000');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Mobile number not registered'), findsOneWidget);

      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('Mobile number not registered'), findsNothing);

      // Registered family phone shows profile picker with relation tags
      await tester.enterText(find.byType(TextField).first, '9876543210');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Select Patient Profile'), findsOneWidget);
      expect(find.text('2 profiles'), findsOneWidget);
      expect(find.text('Self'), findsOneWidget);
      expect(find.text('Spouse'), findsOneWidget);

      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();
      expect(find.text('UHID-2026-001'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
      expect(find.text('login'), findsOneWidget);
    },
  );
}
