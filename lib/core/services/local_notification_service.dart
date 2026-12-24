import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:witte_dental_pms/core/services/firebase_service.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class LocalNotificationService {
  static const String defaultChannelId = 'witte_dental_general';
  static const String defaultChannelName = 'Witte Dental Alerts';
  static const String defaultChannelDescription =
      'Appointment reminders, billing receipts, and clinic alerts.';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        defaultChannelId,
        defaultChannelName,
        description: defaultChannelDescription,
        importance: Importance.high,
      );

  static Future<void> initialize() async {
    if (_initialized || kIsWeb) {
      _initialized = true;
      return;
    }

    try {
      tz.initializeTimeZones();

      const androidInit = AndroidInitializationSettings('ic_notification');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(_androidChannel);

      _initialized = true;
      dPrint('✅ LocalNotificationService initialized');

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          launchDetails?.notificationResponse != null) {
        _onNotificationTap(launchDetails!.notificationResponse!);
      }
    } catch (e) {
      dPrint('❌ LocalNotificationService init failed: $e');
    }
  }

  static Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await initialize();

    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        return await androidPlugin.requestNotificationsPermission() ?? true;
      }

      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosPlugin != null) {
        return await iosPlugin.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }

      final macPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (macPlugin != null) {
        return await macPlugin.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
    } catch (e) {
      dPrint('Notification permission request error: $e');
    }
    return true;
  }

  static NotificationDetails _buildDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        defaultChannelId,
        defaultChannelName,
        channelDescription: defaultChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: Color(0xFF145BD9),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  static Future<void> showNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
    int? id,
  }) async {
    if (kIsWeb) return;
    await initialize();

    final notificationId =
        id ?? DateTime.now().millisecondsSinceEpoch.remainder(1 << 31);
    final payload = data != null ? jsonEncode(data) : null;

    await _plugin.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: _buildDetails(),
      payload: payload,
    );
  }

  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    Map<String, dynamic>? data,
  }) async {
    if (kIsWeb) return;
    await initialize();

    if (scheduledAt.isBefore(DateTime.now())) return;
    final tzDate = tz.TZDateTime.from(scheduledAt, tz.local);
    final payload = data != null ? jsonEncode(data) : null;

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tzDate,
      notificationDetails: _buildDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  static Future<void> cancelAll() async {
    if (kIsWeb) return;
    await _plugin.cancelAll();
  }

  static void _onNotificationTap(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        FirebaseService.handleNotificationPayload(decoded);
      } else if (decoded is Map) {
        FirebaseService.handleNotificationPayload(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (e) {
      dPrint('Notification payload parse failed: $e');
    }
  }
}
