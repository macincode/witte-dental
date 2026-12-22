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
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/settings/profile_security_screen.dart';
import 'package:witte_dental_pms/features/shared/widgets/app_avatar.dart';
import 'package:witte_dental_pms/features/shared/widgets/hospital_ui.dart';
import 'package:witte_dental_pms/features/shared/widgets/role_based_drawer.dart';
import 'package:witte_dental_pms/features/shared/widgets/theme_aware_app_bar.dart';

class _StubSecurityAuthRepo extends AuthRepository {
  _StubSecurityAuthRepo() : super(AuthApiService(ApiServices()), HiveService());

  @override
  bool isLoggedIn() => true;
}

class _StubSecurityAuthController extends AuthController {
  _StubSecurityAuthController({required this.patient})
    : super(_StubSecurityAuthRepo());

  final bool patient;

  late final User _user = User.fromJson({
    'id': 10,
    'first_name': patient ? 'Aarav' : 'Dr. Karthik',
    'surname': patient ? 'Kumar' : 'Rao',
    'email': patient ? 'aarav@wittedental.test' : 'admin@wittedental.test',
    'phone': '9876543210',
    'role_id': patient ? AppConstants.roleIdPatient : AppConstants.roleIdAdmin,
    'hospital_id': 1,
    'global_patient_id': patient ? 'UHID-2026-001' : null,
    'role_permissions': ['*'],
    'permissions': ['*'],
  });

  final Rx<Map<String, dynamic>?> _selected = Rx<Map<String, dynamic>?>(const {
    'id': 10,
    'first_name': 'Aarav',
    'surname': 'Kumar',
    'email': 'aarav@wittedental.test',
    'phone': '9876543210',
    'global_patient_id': 'UHID-2026-001',
    'address': '12 Anna Nagar, Chennai',
    'profession': 'Architect',
  });

  final Rx<Map<String, dynamic>?> _hospital = Rx<Map<String, dynamic>?>(const {
    'id': 1,
    'name': 'Witte Main Clinic',
  });

  @override
  User? get currentUser => _user;

  @override
  bool get isPatient => patient;

  @override
  bool get isAdmin => !patient;

  @override
  bool get isSuperAdmin => false;

  @override
  Map<String, dynamic>? get selectedMember => patient ? _selected.value : null;

  @override
  Map<String, dynamic>? get currentHospital => _hospital.value;

  @override
  Future<void> refreshBranchLocalization() async {}
}

class _StubSecurityService extends SecurityService {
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

class _StubThemeController extends ThemeController {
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

class _StubSecurityApiServices extends ApiServices {
  _StubSecurityApiServices({this.twoFactorEnabled = false});

  final bool twoFactorEnabled;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    Options? options,
  }) async {
    if (path == ApiEndpoints.securitySettings) {
      return Response(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'status': true,
          'data': {
            'two_factor_enabled': twoFactorEnabled,
            'recovery_codes': twoFactorEnabled
                ? ['ABCD-1234', 'EFGH-5678']
                : [],
            'sessions': [
              {
                'id': 1,
                'name': 'Pixel 9 Pro • Android',
                'is_current': true,
                'last_used_at': '2026-12-18 10:30',
              },
              {
                'id': 2,
                'name': 'Chrome • Windows',
                'is_current': false,
                'last_used_at': '2026-12-17 18:10',
              },
            ],
          },
        },
      );
    }
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: {'status': true, 'data': {}},
    );
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> pumpProfileScreen(
    WidgetTester tester, {
    required ThemeData theme,
    bool patient = true,
    bool twoFactorEnabled = false,
    bool pushedFromHome = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final themeCtrl = _StubThemeController();
    if (theme == AppTheme.pureDarkTheme) {
      themeCtrl.setThemeMode(AppThemeMode.pureDark);
    } else if (theme == AppTheme.darkTheme) {
      themeCtrl.setThemeMode(AppThemeMode.dark);
    }

    Get
      ..put<ThemeController>(themeCtrl)
      ..put<ApiServices>(
        _StubSecurityApiServices(twoFactorEnabled: twoFactorEnabled),
      )
      ..put<AuthController>(_StubSecurityAuthController(patient: patient))
      ..put<SecurityService>(_StubSecurityService());

    if (pushedFromHome) {
      await tester.pumpWidget(
        GetMaterialApp(
          theme: theme,
          initialRoute: AppConstants.patientDashboard,
          getPages: [
            GetPage(
              name: AppConstants.patientDashboard,
              page: () => const Scaffold(body: Text('Root Dashboard')),
            ),
            GetPage(
              name: AppConstants.profileSecurityRoute,
              page: () => const ProfileSecurityScreen(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      unawaited(Get.toNamed(AppConstants.profileSecurityRoute));
      await tester.pumpAndSettle();
    } else {
      await tester.pumpWidget(
        GetMaterialApp(theme: theme, home: const ProfileSecurityScreen()),
      );
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'ProfileSecurityScreen renders modern hero, sections, and controls across all themes for patient',
    (tester) async {
      for (final theme in [
        AppTheme.lightTheme,
        AppTheme.darkTheme,
        AppTheme.pureDarkTheme,
      ]) {
        await pumpProfileScreen(tester, theme: theme);

        expect(find.byType(ThemeAwareAppBar), findsOneWidget);
        expect(find.text('Profile & Security'), findsOneWidget);
        expect(find.text('Aarav Kumar'), findsOneWidget);
        expect(find.text('aarav@wittedental.test'), findsOneWidget);
        expect(find.text('Phone: 9876543210'), findsOneWidget);
        expect(find.text('PATIENT PORTAL'), findsNothing);
        expect(find.text('Personal & Emergency Details'), findsOneWidget);
        expect(find.text('Profile & Emergency Info'), findsOneWidget);
        expect(find.text('Profession'), findsOneWidget);
        expect(find.text('Architect'), findsOneWidget);
        expect(find.text('Residential Address'), findsOneWidget);
        expect(find.text('EMERGENCY CONTACT'), findsOneWidget);
        expect(find.text('Security & Preferences'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Appearance'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(HospitalThemeModePicker), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Authentication & Devices'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Change Password'), findsOneWidget);
        expect(find.text('Two-Factor Auth (TOTP)'), findsOneWidget);
        expect(find.text('Active Devices (2)'), findsOneWidget);
        expect(find.text('Current'), findsOneWidget);
        expect(find.text('Revoke'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Delete Account'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Privacy Policy'), findsOneWidget);
        expect(find.text('Delete Account'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      }
    },
  );

  testWidgets(
    'ProfileSecurityScreen shows AppBarBackButton when pushed from PatientDashboard',
    (tester) async {
      await pumpProfileScreen(
        tester,
        theme: AppTheme.lightTheme,
        pushedFromHome: true,
      );

      expect(find.byType(AppBarBackButton), findsOneWidget);
      expect(find.byType(AppLogoDrawerButton), findsNothing);
      expect(find.byTooltip('Refresh'), findsNothing);
      expect(find.byTooltip('Notifications'), findsNothing);
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).drawer, isNull);

      await tester.tap(find.byType(AppBarBackButton));
      await tester.pumpAndSettle();
      expect(find.text('Root Dashboard'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin role sees SaaS password portal notice, Scanner dock toggle, and 2FA disable confirmation',
    (tester) async {
      await pumpProfileScreen(
        tester,
        theme: AppTheme.pureDarkTheme,
        patient: false,
        twoFactorEnabled: true,
      );

      expect(find.text('Dr. Karthik Rao'), findsNWidgets(2));
      expect(find.text('Phone: 9876543210'), findsOneWidget);
      expect(find.text('ADMINISTRATOR'), findsNothing);
      expect(find.text('Witte Scanner Bottom Bar'), findsOneWidget);
      expect(find.text('Profile Details'), findsOneWidget);
      expect(find.text('Visible across clinic directories'), findsOneWidget);
      expect(find.text('Personal & Emergency Details'), findsNothing);

      await tester.scrollUntilVisible(
        find.textContaining('SaaS owner portal'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('SaaS owner portal'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Disable 2FA'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Disable 2FA'));
      await tester.pumpAndSettle();
      expect(find.text('Enabled'), findsOneWidget);

      await tester.tap(find.text('Disable 2FA'));
      await tester.pumpAndSettle();
      expect(find.text('Disable Two-Factor Auth?'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin and Patient can open profile edit sheets with photo picker',
    (tester) async {
      await pumpProfileScreen(
        tester,
        theme: AppTheme.lightTheme,
        patient: false,
      );

      final editButtons = find.widgetWithText(FilledButton, 'Edit');
      expect(editButtons, findsWidgets);
      await tester.tap(editButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.byType(ProfilePhotoPicker), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Profile'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();

      await pumpProfileScreen(
        tester,
        theme: AppTheme.lightTheme,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Edit').first);
      await tester.pumpAndSettle();

      expect(find.text('Profile & Personal Info'), findsOneWidget);
      expect(find.byType(ProfilePhotoPicker), findsOneWidget);
      expect(find.text('Save Details'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Profile & Personal Info'), findsNothing);
    },
  );

  testWidgets(
    'AppAvatar resolves backend image paths and decodes base64 data URIs',
    (tester) async {
      expect(resolveBackendImageUrl(null), isNull);
      expect(resolveBackendImageUrl('   '), isNull);
      expect(resolveBackendImageUrl('null'), isNull);
      expect(
        resolveBackendImageUrl('https://cdn.example.com/a.png'),
        'https://cdn.example.com/a.png',
      );
      final expectedOrigin = ApiEndpoints.baseUrl.replaceFirst(
        RegExp(r'/api/?$'),
        '',
      );
      expect(
        resolveBackendImageUrl('uploads/users/doc.png'),
        '$expectedOrigin/uploads/users/doc.png',
      );

      const tinyPngDataUri =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                AppAvatar(name: 'Karthik Rao', size: 48),
                AppAvatar(imageUrl: tinyPngDataUri, name: 'Aarav', size: 48),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('K'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    },
  );
}
