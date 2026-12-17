import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/admin/presentation/pages/billings.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/admin_bottom_nav.dart';

class _StubBillingAuthRepo extends AuthRepository {
  _StubBillingAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubBillingAuthController extends AuthController {
  _StubBillingAuthController() : super(_StubBillingAuthRepo());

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

class _StubBillingApiServices extends ApiServices {
  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.paymentList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'id': 1,
              'patient_id': 50,
              'patient_name': 'Aarav Kumar',
              'paid_amt': 3500,
              'total_amt': 3500,
              'balance': 0,
              'payment_mode': 'online',
              'payment_channel': 'online',
              'payment_details': '{"method":"upi"}',
              'status': 'completed',
              'created_at': '2026-12-17 10:00:00',
            },
            {
              'id': 2,
              'patient_id': 51,
              'patient_name': 'Meera Nair',
              'paid_amt': 1000,
              'total_amt': 4500,
              'balance': 3500,
              'payment_mode': 'cash',
              'status': 'partial',
              'created_at': '2026-12-16 14:30:00',
            },
          ],
        },
      );
    }

    if (path == ApiEndpoints.getPatientList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'data': [
            {
              'id': 50,
              'first_name': 'Aarav',
              'surname': 'Kumar',
              'phone': '9876543210',
            },
            {
              'id': 51,
              'first_name': 'Meera',
              'surname': 'Nair',
              'phone': '9876501234',
            },
          ],
        },
      );
    }

    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {
        'data': {
          'payment_stats': {
            'collected_this_month': 4500,
            'pending_payments': 3500,
          },
        },
      },
    );
  }

  @override
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == ApiEndpoints.getAccountsList) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': [
            {
              'date': '2026-12',
              'patient_clinic_income': 185000,
              'pharmacy_income': 35000,
              'membership_income': 25000,
              'emi_income': 0,
              'pharmacy_account': 22000,
              'inventory_accounts': 14000,
              'lab_accounts': 18000,
              'stationery_accounts': 2500,
              'staff_salary': 45000,
              'doctor_salary': 60000,
              'consultant_payment': 10000,
              'credit_note_refunds': 0,
            },
            {
              'date': '2026-11',
              'patient_clinic_income': 160000,
              'pharmacy_income': 30000,
              'membership_income': 20000,
              'emi_income': 0,
              'pharmacy_account': 18000,
              'inventory_accounts': 12000,
              'lab_accounts': 15000,
              'stationery_accounts': 2000,
              'staff_salary': 45000,
              'doctor_salary': 55000,
              'consultant_payment': 8000,
              'credit_note_refunds': 0,
            },
          ],
        },
      );
    }

    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {
        'status': true,
        'data': {'total_income': 245000, 'total_expense': 171500},
      },
    );
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> pumpBillings(
    WidgetTester tester, {
    required Size size,
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Get
      ..put<ApiServices>(_StubBillingApiServices())
      ..put<AuthController>(_StubBillingAuthController());

    await tester.pumpWidget(
      GetMaterialApp(theme: theme, home: const BillingScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'BillingScreen renders summary, chart, and statements across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpBillings(tester, size: const Size(360, 640), theme: theme);

        expect(find.text('Accounts & Billings'), findsOneWidget);
        expect(find.text('Accounts Summary'), findsOneWidget);
        expect(find.text('Patient Payments'), findsOneWidget);
        expect(find.text('Total Income'), findsOneWidget);
        expect(find.text('Total Expense'), findsOneWidget);
        expect(find.text('Net Balance'), findsOneWidget);
        expect(find.text('Monthly Income vs Expense'), findsOneWidget);

        final incomeBottom = tester.getBottomLeft(find.text('Total Income')).dy;
        final searchTop = tester.getTopLeft(find.byType(TextField).first).dy;
        expect(searchTop, greaterThan(incomeBottom));

        await tester.scrollUntilVisible(
          find.text('Month: 2026-12'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Month: 2026-12'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'BillingScreen switches to Patient Payments, filters Paid/Unpaid, and searches cleanly',
    (tester) async {
      await pumpBillings(
        tester,
        size: const Size(390, 844),
        theme: AppTheme.lightTheme,
      );

      expect(find.byType(HospitalAnimatedTabStack), findsOneWidget);

      await tester.tap(find.text('Patient Payments'));
      await tester.pumpAndSettle();

      expect(find.text('Paid Patients (1)'), findsOneWidget);
      expect(find.text('Unpaid (1)'), findsOneWidget);
      expect(find.text('2 records'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
      final paidBottom = tester
          .getBottomLeft(find.text('Paid Patients (1)'))
          .dy;
      final paymentSearchTop = tester
          .getTopLeft(find.byType(TextField).first)
          .dy;
      expect(paymentSearchTop, greaterThan(paidBottom));
      expect(find.text('Aarav Kumar'), findsOneWidget);
      expect(find.text('Meera Nair'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Unpaid'));
      await tester.pumpAndSettle();
      expect(find.text('1 record'), findsOneWidget);
      expect(find.text('Meera Nair'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'All'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Aarav');
      await tester.pumpAndSettle();
      expect(find.text('1 record'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
    },
  );
}
