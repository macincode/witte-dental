import 'dart:async';

import 'package:dio/dio.dart' show Options;
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/constants/storage_keys.dart';
import 'package:witte_dental_pms/core/services/app_config.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/services/local_notification_service.dart';
import 'package:witte_dental_pms/core/services/notification_badge_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class FirebaseService {
  static FirebaseAnalytics? _analytics;
  static FirebaseCrashlytics? _crashlytics;
  static late FirebasePerformance _performance;
  static FirebaseMessaging? _messaging;
  static FirebaseRemoteConfig? _remoteConfig;
  static StreamSubscription<String>? _registrationSubscription;
  static StreamSubscription<RemoteMessage>? _foregroundMessageSub;
  static StreamSubscription<RemoteMessage>? _openedAppSub;
  static String? _latestToken;
  static Future<void>? _inFlightTokenUpload;
  static String? _inFlightTokenKey;
  static String? _lastUploadedTokenKey;
  static Map<String, dynamic>? _pendingNotificationData;

  static Options _deviceTokenRequestOptions({Map<String, dynamic>? headers}) =>
      Options(
        headers: headers,
        validateStatus: (status) => status != null && status <= 422,
        sendTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
      );

  static FirebaseAnalytics get analytics => _analytics!;
  static FirebaseAnalytics? get analyticsOrNull => _analytics;
  static FirebaseCrashlytics get crashlytics => _crashlytics!;
  static FirebasePerformance get performance => _performance;
  static FirebaseMessaging get messaging => _messaging!;
  static FirebaseRemoteConfig get remoteConfig => _remoteConfig!;
  static String? get latestDeviceToken => _latestToken;

  static String? get currentOrSavedDeviceToken =>
      _latestToken ?? HiveService.getSetting<String>(StorageKeys.fcmToken);

  /// Clears session upload cache so the next signed-in user registers cleanly.
  static void resetSessionRegistration() {
    _lastUploadedTokenKey = null;
    _pendingNotificationData = null;
  }

  /// Initialize Firebase services without blocking cold launch on network or IPC calls.
  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp().timeout(const Duration(seconds: 5));

      _analytics = FirebaseAnalytics.instance;
      unawaited(_analytics!.setAnalyticsCollectionEnabled(!kDebugMode));

      _crashlytics = FirebaseCrashlytics.instance;
      unawaited(_crashlytics!.setCrashlyticsCollectionEnabled(!kDebugMode));

      FlutterError.onError = _crashlytics!.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        _crashlytics!.recordError(error, stack, fatal: true);
        return true;
      };

      final perf = FirebasePerformance.instance;
      _performance = perf;
      unawaited(perf.setPerformanceCollectionEnabled(!kDebugMode));

      unawaited(LocalNotificationService.initialize());

      _messaging = FirebaseMessaging.instance;
      unawaited(_setupMessagingListeners());

      _remoteConfig = FirebaseRemoteConfig.instance;
      unawaited(_setupRemoteConfig());

      dPrint('✅ Firebase services initialized successfully');
    } catch (e, stackTrace) {
      dPrint('❌ Firebase initialization failed: $e');
      if (_crashlytics != null) {
        await _crashlytics!.recordError(e, stackTrace);
      }
    }
  }

  static Future<void> _setupMessagingListeners() async {
    try {
      await _registrationSubscription?.cancel();
      _registrationSubscription = _messaging!.onRegistered.listen((fid) {
        _latestToken = fid;
        dPrint('📱 FCM Registration FID: $fid');
        unawaited(_uploadDeviceToken(fid, tokenType: 'fid'));
      });

      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );

      await _foregroundMessageSub?.cancel();
      _foregroundMessageSub = FirebaseMessaging.onMessage.listen((
        RemoteMessage message,
      ) {
        dPrint('📨 Received foreground message: ${message.messageId}');
        final enabled =
            HiveService.getSetting<bool>(StorageKeys.notificationsEnabled) ??
            true;
        final hasVisibleContent =
            message.notification != null ||
            (message.data['title']?.toString().isNotEmpty ?? false) ||
            (message.data['body']?.toString().isNotEmpty ?? false);
        if (enabled && hasVisibleContent) {
          NotificationBadgeService.increment();
          _showForegroundLocalNotification(message);
        }
        _trackMessageAnalytics(message);
      });

      await _openedAppSub?.cancel();
      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((
        RemoteMessage message,
      ) {
        dPrint('📱 App opened from notification: ${message.messageId}');
        _handleMessage(message);
      });

      final initialMessage = await _messaging!.getInitialMessage().timeout(
        const Duration(seconds: 4),
        onTimeout: () => null,
      );
      if (initialMessage != null) {
        _handleMessage(initialMessage);
      }
    } catch (e) {
      dPrint('❌ Messaging listener setup failed: $e');
    }
  }

  /// Request permission contextually (e.g. after login or in Settings) and sync token with backend.
  static Future<bool> syncDeviceRegistration({
    bool requestPermissionIfNeeded = true,
  }) async {
    try {
      if (_messaging == null) return false;

      if (requestPermissionIfNeeded) {
        final settings = await _messaging!.requestPermission();
        final granted =
            settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
        await HiveService.saveSetting(
          StorageKeys.notificationsEnabled,
          granted,
        );
        if (!granted) {
          dPrint('⚠️ Notification permission not granted');
          return false;
        }
      }

      await _messaging!.register();
      if (_latestToken != null && _latestToken!.isNotEmpty) {
        await _uploadDeviceToken(_latestToken!, tokenType: 'fid');
      }
      return true;
    } catch (e) {
      dPrint('❌ Device notification sync failed: $e');
      return false;
    }
  }

  static Future<void> _uploadDeviceToken(
    String token, {
    required String tokenType,
  }) async {
    if (token.isEmpty ||
        !Get.isRegistered<ApiServices>() ||
        !Get.isRegistered<AuthController>()) {
      return;
    }
    final auth = Get.find<AuthController>();
    final authToken = auth.token;
    if (authToken == null || authToken.isEmpty) return;

    final uploadKey =
        '${auth.currentUser?.id ?? ''}:$authToken:$tokenType:$token';
    if (_lastUploadedTokenKey == uploadKey) return;

    if (_inFlightTokenUpload != null) {
      if (_inFlightTokenKey == uploadKey) {
        await _inFlightTokenUpload;
        return;
      }
      try {
        await _inFlightTokenUpload;
      } catch (_) {}
    }

    if (_lastUploadedTokenKey == uploadKey) return;

    _inFlightTokenKey = uploadKey;
    final uploadFuture = () async {
      try {
        final currentAuth = Get.find<AuthController>();
        if (currentAuth.token == null || currentAuth.token!.isEmpty) return;

        await HiveService.saveSetting(StorageKeys.fcmToken, token);
        final api = Get.find<ApiServices>();
        final response = await api.post(
          ApiEndpoints.deviceTokens,
          data: {
            'token': token,
            'token_type': tokenType,
            'platform': AppConfig.platformName.toLowerCase(),
            'device_name': AppConfig.deviceModel,
            'app_version': AppConfig.fullVersion,
          },
          options: _deviceTokenRequestOptions(),
        );
        if (response.statusCode != null && response.statusCode! < 300) {
          _lastUploadedTokenKey = uploadKey;
        } else {
          dPrint('⚠️ Device token upload skipped: HTTP ${response.statusCode}');
        }
      } catch (e) {
        dPrint('⚠️ Device token upload skipped: $e');
      } finally {
        _inFlightTokenUpload = null;
        _inFlightTokenKey = null;
      }
    }();
    _inFlightTokenUpload = uploadFuture;
    await uploadFuture;
  }

  static Future<void> unregisterDeviceToken({
    String? tokenOverride,
    Map<String, dynamic>? authHeaders,
    bool unregisterMessaging = false,
  }) async {
    try {
      _lastUploadedTokenKey = null;
      NotificationBadgeService.reset();
      final token = tokenOverride ?? currentOrSavedDeviceToken;
      if (Get.isRegistered<ApiServices>() &&
          token != null &&
          token.isNotEmpty) {
        await Get.find<ApiServices>().delete(
          ApiEndpoints.deviceTokens,
          data: {'token': token},
          options: _deviceTokenRequestOptions(headers: authHeaders),
        );
      }
      if (unregisterMessaging && _messaging != null) {
        await _messaging!.unregister();
        _latestToken = null;
      }
    } catch (e) {
      dPrint('⚠️ Device token unregister skipped: $e');
    }
  }

  static void _showForegroundLocalNotification(RemoteMessage message) {
    final enabled =
        HiveService.getSetting<bool>(StorageKeys.notificationsEnabled) ?? true;
    if (!enabled) return;

    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'Witte Dental PMS';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return;

    unawaited(
      LocalNotificationService.showNotification(
        title: title,
        body: body,
        data: message.data,
      ),
    );
  }

  static void _trackMessageAnalytics(RemoteMessage message) {
    _analytics?.logEvent(
      name: 'notification_received',
      parameters: {
        'message_id': message.messageId ?? 'unknown',
        'type': (message.data['type'] ?? 'general').toString(),
      },
    );
  }

  static Future<void> _setupRemoteConfig() async {
    try {
      await _remoteConfig!.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 12),
          minimumFetchInterval: kDebugMode
              ? const Duration(minutes: 1)
              : const Duration(hours: 1),
        ),
      );

      await _remoteConfig!.setDefaults({
        'app_maintenance_mode': false,
        'min_app_version': '1.0.0',
        'feature_chat_enabled': true,
        'feature_telemedicine_enabled': false,
        'api_base_url': ApiEndpoints.baseUrl,
      });

      // Fetch in background so slow/offline networks never stall app startup.
      unawaited(
        _remoteConfig!
            .fetchAndActivate()
            .timeout(const Duration(seconds: 12))
            .then((_) => dPrint('✅ Remote Config initialized'))
            .catchError((Object e) {
              dPrint('⚠️ Remote Config fetch skipped: $e');
            }),
      );
    } catch (e) {
      dPrint('❌ Remote Config setup failed: $e');
    }
  }

  static void _handleMessage(RemoteMessage message) {
    _trackMessageAnalytics(message);
    handleNotificationPayload(message.data);
  }

  /// Routes any notification payload queued while on splash or before login.
  static void consumePendingNotification() {
    final pending = _pendingNotificationData;
    if (pending == null) return;
    _pendingNotificationData = null;
    handleNotificationPayload(pending);
  }

  static void handleNotificationPayload(Map<String, dynamic> data) {
    final currentRoute = Get.currentRoute;
    final onSplashOrUnready =
        currentRoute.isEmpty ||
        currentRoute == AppConstants.splashRoute ||
        !Get.isRegistered<AuthController>();
    if (onSplashOrUnready) {
      _pendingNotificationData = Map<String, dynamic>.from(data);
      return;
    }

    final auth = Get.find<AuthController>();
    if (!auth.isLoggedIn) {
      _pendingNotificationData = Map<String, dynamic>.from(data);
      return;
    }

    final type = (data['type'] ?? '').toString().trim().toLowerCase();
    switch (type) {
      case 'appointment_reminder':
      case 'appointment_booked':
      case 'appointment_rescheduled':
      case 'appointment_status_updated':
      case 'appointment_cancelled':
      case 'appointment_delay':
      case 'queue_update':
      case 'waitlist_offer':
        if (auth.isPatient) {
          Get.toNamed(AppConstants.patientAppointmentsRoute);
        } else if (auth.isDoctor) {
          Get.toNamed(AppConstants.doctorAppointmentsRoute);
        } else {
          Get.toNamed(AppConstants.appointmentScreen);
        }
        break;
      case 'payment_due':
      case 'payment_received':
      case 'payment_success':
      case 'invoice':
      case 'billing_emi':
        if (auth.isPatient) {
          Get.toNamed(AppConstants.patientPaymentsRoute);
        } else {
          Get.toNamed(AppConstants.billings);
        }
        break;
      case 'salary_paid':
      case 'salary_credited':
        Get.toNamed(AppConstants.payslipRoute);
        break;
      case 'enquiry':
      case 'inquiry':
        if (auth.isPatient) {
          Get.toNamed(AppConstants.patientEnquiryRoute);
        } else {
          Get.toNamed(AppConstants.inquiryScreen);
        }
        break;
      case 'system_update':
        Get.snackbar(
          data['title']?.toString() ?? 'System Update',
          data['message']?.toString() ?? 'A system update is available.',
          snackPosition: SnackPosition.BOTTOM,
        );
        break;
      default:
        if (auth.isSuperAdmin) {
          Get.toNamed(AppConstants.superAdminNotifications);
        } else {
          Get.toNamed(AppConstants.notificationsRoute);
        }
    }
  }

  static Future<void> logEvent(
    String name,
    Map<String, Object>? parameters,
  ) async {
    try {
      await _analytics?.logEvent(name: name, parameters: parameters);
    } catch (e) {
      dPrint('❌ Analytics event logging failed: $e');
    }
  }

  static Future<void> logError(
    dynamic error,
    StackTrace? stackTrace, {
    String? reason,
  }) async {
    try {
      await _crashlytics?.recordError(error, stackTrace, reason: reason);
    } catch (e) {
      dPrint('❌ Error logging failed: $e');
    }
  }

  static Future<void> setUserProperties({
    required String userId,
    String? userRole,
    String? hospitalId,
  }) async {
    try {
      await _analytics?.setUserId(id: userId);
      await _analytics?.setUserProperty(name: 'user_role', value: userRole);
      await _analytics?.setUserProperty(name: 'hospital_id', value: hospitalId);

      await _crashlytics?.setUserIdentifier(userId);
      await _crashlytics?.setCustomKey('user_role', userRole ?? 'unknown');
      await _crashlytics?.setCustomKey('hospital_id', hospitalId ?? 'unknown');
    } catch (e) {
      dPrint('❌ User properties setup failed: $e');
    }
  }

  static T getRemoteConfigValue<T>(String key, T defaultValue) {
    try {
      final value = _remoteConfig?.getValue(key);
      if (value == null) return defaultValue;

      if (T == bool) return value.asBool() as T;
      if (T == int) return value.asInt() as T;
      if (T == double) return value.asDouble() as T;
      if (T == String) return value.asString() as T;

      return defaultValue;
    } catch (e) {
      dPrint('❌ Remote Config value retrieval failed: $e');
      return defaultValue;
    }
  }

  static Trace createTrace(String name) {
    return _performance.newTrace(name);
  }
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  dPrint('📨 Background message: ${message.messageId}');
}
