import 'dart:async' show unawaited;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart' show Firebase;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/services/offline_sync_service.dart';
import 'package:witte_dental_pms/core/services/security_service.dart';
import 'package:witte_dental_pms/core/services/version_check_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/features/admin/data/services/admin_api_service.dart';
import 'package:witte_dental_pms/features/auth/data/api/auth_api_service.dart';
import 'package:witte_dental_pms/features/auth/domain/repositories/auth_repository.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';
import 'package:witte_dental_pms/features/shared/widgets/security_gate_widget.dart';

import 'app/routes/app_pages.dart';
import 'core/config/app_config.dart';
import 'core/config/hive_config.dart';
import 'core/constants/app_constants.dart';
import 'core/controllers/language_controller.dart';
import 'core/controllers/network_controller.dart';
import 'core/controllers/theme_controller.dart';
import 'core/localization/app_translations.dart';
import 'core/services/app_config.dart' as config;
import 'core/services/firebase_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/controllers/auth_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable edge-to-edge layout for Android 15/16+ and support adaptive orientations
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Initialize global services
  await _initializeServices();

  runApp(const WitteDentalApp());
}

/// Initialize all global services required before rendering the first frame;
/// defer network and messaging initialization so SplashPage appears immediately.
Future<void> _initializeServices() async {
  try {
    // Initialize App Configuration (bounded local platform query)
    await config.AppConfig.initialize();

    // Set environment based on build mode
    AppConfig.setEnvironment(kReleaseMode ? Environment.prod : Environment.dev);

    // Initialize Hive
    await HiveConfig.init();

    // Initialize HiveService after HiveConfig
    final hiveService = HiveService();
    await hiveService.init();

    // Initialize GetX dependencies
    Get
      ..put(ApiServices())
      ..put(hiveService)
      ..put(AuthApiService(Get.find()))
      ..put(AdminApiService(Get.find()))
      ..put(AuthRepository(Get.find(), Get.find()))
      ..put(NetworkController())
      ..put(ThemeController())
      ..put(LanguageController())
      ..put(AuthController(Get.find()));

    Get.find<AuthController>().checkAuthStatus();
    Get.put(SecurityService(), permanent: true);

    final offlineSyncService = OfflineSyncService();
    await offlineSyncService.init();
    Get.put(offlineSyncService, permanent: true);

    final versionCheckService = VersionCheckService();
    Get.put(versionCheckService, permanent: true);

    // Initialize Firebase, Remote Config, Notifications, and version check in background
    // so runApp() renders SplashPage immediately instead of stalling on native splash.
    unawaited(FirebaseService.initialize());
    unawaited(versionCheckService.checkForUpdate());

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );

    dPrint('✅ Core services initialized successfully');
  } catch (e, stackTrace) {
    dPrint('❌ Service initialization failed: $e');
    await FirebaseService.logError(
      e,
      stackTrace,
      reason: 'Service initialization failed',
    );
  }
}

class WitteDentalApp extends StatelessWidget {
  const WitteDentalApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    return Obx(
      () => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        title: AppConstants.appName,
        theme: AppTheme.lightTheme,
        darkTheme: themeController.activeDarkTheme,
        themeMode: themeController.themeMode,
        locale: const Locale('en', 'US'),
        fallbackLocale: const Locale('en', 'US'),
        translations: AppTranslations(),
        initialRoute: AppConstants.splashRoute,
        getPages: AppPages.routes,
        defaultTransition: Transition.rightToLeftWithFade,
        transitionDuration: const Duration(milliseconds: 240),

        // Global error handling
        builder: (context, child) {
          // Handle global errors
          ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
            FirebaseService.logError(
              errorDetails.exception,
              errorDetails.stack,
              reason: 'Widget error: ${errorDetails.library}',
            );
            return _buildErrorWidget(errorDetails);
          };

          final mq = MediaQuery.of(context);
          final shortestSide = mq.size.shortestSide;
          // Compensate Android "Standard" display width (~360dp) so cards and
          // typography match the crisp proportions of "Small" display mode (~412dp).
          final densityComp = shortestSide > 0 && shortestSide < 395
              ? (shortestSide / 414).clamp(0.84, 1.0)
              : 1.0;
          final effectiveScale = (mq.textScaler.scale(1) * densityComp).clamp(
            0.80,
            1.12,
          );

          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(effectiveScale)),
            child: SecurityGateWidget(child: child ?? const SizedBox.shrink()),
          );
        },

        // Navigation observer for analytics
        navigatorObservers: [
          if (Firebase.apps.isNotEmpty &&
              FirebaseService.analyticsOrNull != null)
            FirebaseAnalyticsObserver(
              analytics: FirebaseService.analyticsOrNull!,
            ),
        ],
      ),
    );
  }

  /// Build custom error widget
  Widget _buildErrorWidget(FlutterErrorDetails errorDetails) {
    return Material(
      child: ColoredBox(
        color: Colors.red.shade50,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, color: Colors.red.shade700, size: 48),
                const SizedBox(height: 16),
                Text(
                  'Something went wrong',
                  style: TextStyle(
                    color: Colors.red.shade700,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  config.AppConfig.isDebug
                      ? errorDetails.exception.toString()
                      : 'Please restart the app',
                  style: TextStyle(color: Colors.red.shade600, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
