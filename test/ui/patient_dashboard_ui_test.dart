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
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/patients/patient_dashboard.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class _StubPatientAuthRepo extends AuthRepository {
  _StubPatientAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubPatientAuthController extends AuthController {
  _StubPatientAuthController() : super(_StubPatientAuthRepo());

  final User _user = User.fromJson({
    'id': 10,
    'first_name': 'Aarav',
    'surname': 'Kumar',
    'email': 'aarav@wittedental.test',
    'role_id': AppConstants.roleIdPatient,
    'hospital_id': 1,
    'global_patient_id': 'UHID-2026-001',
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  final RxList<dynamic> _members = <dynamic>[
    {
      'id': 10,
      'first_name': 'Aarav',
      'surname': 'Kumar',
      'global_patient_id': 'UHID-2026-001',
    },
    {
      'id': 11,
      'first_name': 'Diya',
      'surname': 'Kumar',
      'global_patient_id': 'UHID-2026-002',
    },
  ].obs;

  final Rx<Map<String, dynamic>?> _selected = Rx<Map<String, dynamic>?>(const {
    'id': 10,
    'first_name': 'Aarav',
    'surname': 'Kumar',
    'global_patient_id': 'UHID-2026-001',
  });

  final Rx<Map<String, dynamic>?> _mockHospital = Rx<Map<String, dynamic>?>(
    const {'id': 1, 'name': 'Witte Main Clinic'},
  );

  @override
  User? get currentUser => _user;

  @override
  bool get isPatient => true;

  @override
  List<dynamic> get patientMembers => _members;

  @override
  Map<String, dynamic>? get selectedMember => _selected.value;

  @override
  Map<String, dynamic>? get currentHospital => _mockHospital.value;

  @override
  bool hasModuleAccess(String module) => module != 'timeline';

  @override
  Future<void> selectPatientMember(Map<String, dynamic> member) async {
    _selected.value = Map<String, dynamic>.from(member);
  }

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubPatientApiServices extends ApiServices {
  _StubPatientApiServices({
    this.emptyAppointments = false,
    this.mixedAppointments = false,
  });

  final bool emptyAppointments;
  final bool mixedAppointments;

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
          'dashboard_stats': {'upcoming_count': emptyAppointments ? 0 : 1},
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
    if (path == ApiEndpoints.patientAppointment) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': emptyAppointments
              ? []
              : mixedAppointments
              ? [
                  {
                    'id': 99,
                    'treatment_name': 'Completed Checkup',
                    'doctor_name': 'Dr. Karthik Rao',
                    'appointment_date': '2026-12-01 09:00:00',
                    'appointment_status': 'Completed',
                  },
                  {
                    'id': 102,
                    'treatment_name': 'Crown Fitting',
                    'doctor_name': 'Dr. Priya Nair',
                    'appointment_date': '2026-12-28 11:00:00',
                    'appointment_status': 'Scheduled',
                  },
                  {
                    'id': 101,
                    'treatment_name': 'Root Canal Review',
                    'doctor_name': 'Dr. Priya Nair',
                    'appointment_date': '2026-12-22 10:30:00',
                    'appointment_status': 'Scheduled',
                  },
                ]
              : [
                  {
                    'id': 101,
                    'treatment_name': 'Root Canal Review',
                    'doctor_name': 'Dr. Priya Nair',
                    'appointment_date': '2026-12-22 10:30:00',
                    'appointment_status': 'Scheduled',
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

class _StubDashboardSecurityService extends SecurityService {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  void onClose() {}

  @override
  Future<void> refreshBiometricCapabilities() async {}
}

class _StubDashboardThemeController extends ThemeController {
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

void main() {
  tearDown(Get.reset);

  Future<void> pumpPatientDashboard(
    WidgetTester tester, {
    required Size size,
    required ThemeData theme,
    bool emptyAppointments = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final themeCtrl = _StubDashboardThemeController();
    if (theme == AppTheme.pureDarkTheme) {
      themeCtrl.setThemeMode(AppThemeMode.pureDark);
    } else if (theme == AppTheme.darkTheme) {
      themeCtrl.setThemeMode(AppThemeMode.dark);
    }

    Get
      ..put<ThemeController>(themeCtrl)
      ..put<ApiServices>(
        _StubPatientApiServices(emptyAppointments: emptyAppointments),
      )
      ..put<AuthController>(_StubPatientAuthController())
      ..put<SecurityService>(_StubDashboardSecurityService());

    await tester.pumpWidget(
      GetMaterialApp(theme: theme, home: const PatientDashboard()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'PatientDashboard renders hero, family switcher, appointment card, and shortcuts across all themes',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpPatientDashboard(
          tester,
          size: const Size(360, 640),
          theme: theme,
        );

        expect(find.byType(AppLogoDrawerButton), findsOneWidget);
        expect(find.byType(AppBarActionButton), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(find.byTooltip('Refresh'), findsNothing);
        expect(find.text('Witte Main Clinic'), findsWidgets);
        expect(find.text('UHID: UHID-2026-001'), findsOneWidget);
        expect(find.text('Book Appointment'), findsOneWidget);
        final askAiFinder = find.byTooltip('Ask AI');
        expect(askAiFinder, findsOneWidget);
        expect(
          tester
              .widget<FloatingActionButton>(find.byType(FloatingActionButton))
              .shape,
          const CircleBorder(),
        );
        expect(find.text('Ask AI'), findsNothing);
        expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
        expect(find.text('Memberships'), findsNothing);
        expect(find.text('Visit Timeline'), findsNothing);
        expect(find.text('Clinical Record'), findsNothing);
        expect(find.text('My Visits'), findsNothing);
        expect(find.text('Active Family Profile'), findsOneWidget);
        expect(find.text('NEXT APPOINTMENT'), findsOneWidget);
        expect(find.text('Root Canal Review'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Care Shortcuts'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Care Shortcuts'), findsOneWidget);
        expect(find.text('Prescriptions'), findsNothing);
        expect(find.text('Payments'), findsNothing);
        expect(find.text('Tooth & Plans'), findsOneWidget);
        expect(find.text('Tele-Care'), findsOneWidget);
        expect(find.text('Lab Cases'), findsOneWidget);
        expect(find.text('Loyalty & Refills'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Profile & Security'), findsOneWidget);
        expect(find.byType(AppLogoDrawerButton), findsWidgets);
        expect(find.byTooltip('Notifications'), findsWidgets);
        expect(find.byTooltip('Refresh'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'PatientDashboard opens family profile switcher sheet and shows empty visit CTA cleanly',
    (tester) async {
      await pumpPatientDashboard(
        tester,
        size: const Size(390, 844),
        theme: AppTheme.lightTheme,
        emptyAppointments: true,
      );

      expect(find.text('No Upcoming Visits'), findsOneWidget);
      expect(find.text('Book'), findsOneWidget);

      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();

      expect(find.text('Switch Family Profile'), findsOneWidget);
      expect(find.text('Diya Kumar'), findsOneWidget);

      await tester.tap(find.text('Diya Kumar'));
      await tester.pumpAndSettle();

      expect(find.text('UHID: UHID-2026-002'), findsOneWidget);
    },
  );

  testWidgets(
    'PatientDashboard filters out completed visits and shows earliest upcoming appointment',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Get
        ..put<ApiServices>(_StubPatientApiServices(mixedAppointments: true))
        ..put<AuthController>(_StubPatientAuthController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const PatientDashboard(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('NEXT APPOINTMENT'), findsOneWidget);
      expect(find.text('Root Canal Review'), findsOneWidget);
      expect(find.text('Completed Checkup'), findsNothing);
      expect(find.text('Active Visits'), findsOneWidget);
      expect(find.text('2'), findsNWidgets(2));
    },
  );
}
