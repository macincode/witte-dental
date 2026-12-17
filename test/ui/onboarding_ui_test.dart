import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/auth/presentation/pages/login_page.dart';
import 'package:witte_dental_pms/features/onboarding/data/models/onboarding_model.dart';
import 'package:witte_dental_pms/features/onboarding/presentation/pages/onboarding_screen.dart';

class _TestAuthRepository extends AuthRepository {
  _TestAuthRepository() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => false;

  @override
  Future<Map<String, dynamic>> checkPatientMobile(String phone) async {
    return {
      'status': true,
      'members_list': [
        {
          'id': 101,
          'first_name': 'Aarav',
          'surname': 'Kumar',
          'global_patient_id': 'UHID-2026-001',
        },
        {
          'id': 102,
          'first_name': 'Meera',
          'surname': 'Kumar',
          'global_patient_id': 'UHID-2026-002',
        },
      ],
    };
  }
}

void main() {
  tearDown(Get.reset);

  testWidgets(
    'OnboardingScreen renders dental slides, animations, and transitions cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const OnboardingScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('WITTE'), findsOneWidget);
      expect(find.text(OnboardingData.pages.first.title), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(OnboardingData.pages[1].title), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(OnboardingData.pages[2].title), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(OnboardingData.pages[3].title), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
    },
  );

  testWidgets(
    'LoginPage switches portal modes and displays patient member picker',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Get.put<AuthController>(AuthController(_TestAuthRepository()));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.darkTheme,
          home: const LoginPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Witte Dental'), findsOneWidget);
      expect(find.text('Staff / Doctor / Admin'), findsOneWidget);
      expect(find.text('Patient Portal'), findsOneWidget);
      expect(find.text('Email or Phone'), findsOneWidget);

      // Switch to Patient Portal
      await tester.tap(find.text('Patient Portal'));
      await tester.pumpAndSettle();
      expect(find.text('Continue'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '9876543210');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Select Patient Profile'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Kumar'), findsOneWidget);

      await tester.tap(find.text('Aarav Kumar'));
      await tester.pumpAndSettle();

      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('login'), findsOneWidget);
    },
  );
}
