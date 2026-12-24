import 'dart:async';

import 'package:dio/dio.dart' show Options;
import 'package:get/get.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import 'dio_service.dart';

/// Shared reactive unread notification counter for header bells across all roles.
class NotificationBadgeService {
  NotificationBadgeService._();

  static final RxInt unreadCount = 0.obs;

  static String? _lastSessionKey;
  static bool _hasLoaded = false;
  static Future<void>? _inFlightFetch;
  static String? _inFlightKey;

  static String roleSlugFor(AuthController auth) {
    final user = auth.currentUser;
    if (user == null) return AppConstants.rolePatient;
    if (auth.isAdmin || auth.isAdminStaff) return AppConstants.roleAdmin;
    return auth.getRoleFromRoleId(user.roleId);
  }

  static int targetIdFor(AuthController auth) {
    final user = auth.currentUser;
    if (auth.isPatient) {
      final selectedId = int.tryParse('${auth.selectedMember?['id'] ?? ''}');
      if (selectedId != null && selectedId > 0) return selectedId;
    }
    return user?.id ?? 0;
  }

  static bool isUnread(Map<String, dynamic> item, {String roleSlug = ''}) {
    final readFlag = item['is_read'];
    if (readFlag is bool) return !readFlag;
    if (readFlag is num) return readFlag == 0;
    final roleStatusKey = roleSlug.isNotEmpty ? '${roleSlug}_status' : '';
    final status =
        (item['status'] ??
                (roleStatusKey.isNotEmpty ? item[roleStatusKey] : '') ??
                '')
            .toString()
            .trim()
            .toLowerCase();
    if (status == 'waiting' || status == 'unread' || status == 'new') {
      return true;
    }
    return item['read_at'] == null && status.isEmpty;
  }

  static List<Map<String, dynamic>> parseNotificationsList(dynamic body) {
    var raw = <dynamic>[];
    if (body is List) {
      raw = body;
    } else if (body is Map) {
      final nested = body['notifications'] ?? body['data'];
      if (nested is List) {
        raw = nested;
      } else if (nested is Map && nested['data'] is List) {
        raw = nested['data'] as List;
      }
    }
    return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }

  static String _sessionKey(AuthController auth) {
    final role = auth.isSuperAdmin ? 'super_admin' : roleSlugFor(auth);
    final targetId = targetIdFor(auth);
    final hospId = auth.activeHospitalId ?? '';
    return '${identityHashCode(auth)}:${auth.token ?? ''}:$role:$targetId:$hospId';
  }

  /// Fetches unread count once per active user/member/branch session.
  /// Safe to invoke from widget `build` / `initState`: never mutates `unreadCount`
  /// synchronously before an `await`.
  static Future<void> ensureLoaded() async {
    if (!Get.isRegistered<ApiServices>() ||
        !Get.isRegistered<AuthController>()) {
      return;
    }
    final auth = Get.find<AuthController>();
    if (auth.currentUser == null && !auth.isLoggedIn) return;

    final key = _sessionKey(auth);
    if (_lastSessionKey == key && _hasLoaded) return;
    if (_inFlightFetch != null && _inFlightKey == key) {
      return _inFlightFetch;
    }

    if (_lastSessionKey != key) {
      _lastSessionKey = key;
      _hasLoaded = false;
      // Clear any previous account's stale badge in a microtask (outside build).
      scheduleMicrotask(() {
        if (_lastSessionKey == key && !_hasLoaded) {
          unreadCount.value = 0;
        }
      });
    }

    return _fetchForKey(auth, key);
  }

  /// Forces a fresh unread count fetch for the active session.
  static Future<void> refresh() async {
    if (!Get.isRegistered<ApiServices>() ||
        !Get.isRegistered<AuthController>()) {
      return;
    }
    final auth = Get.find<AuthController>();
    if (auth.currentUser == null && !auth.isLoggedIn) return;

    final key = _sessionKey(auth);
    _lastSessionKey = key;
    if (_inFlightFetch != null && _inFlightKey == key) {
      return _inFlightFetch;
    }
    return _fetchForKey(auth, key);
  }

  static Future<void> _fetchForKey(AuthController auth, String key) async {
    final api = Get.find<ApiServices>();
    _inFlightKey = key;

    final future = () async {
      try {
        final opts = Options(
          validateStatus: (s) => s != null && s <= 599,
          extra: const {'suppressErrorPage': true, 'skipOfflineQueue': true},
        );

        var count = unreadCount.value;
        if (auth.isSuperAdmin) {
          final response = await api.get(
            ApiEndpoints.adminNotificationsUnread,
            options: opts,
          );
          if ((response.statusCode ?? 500) < 400) {
            final body = response.data;
            if (body is int) {
              count = body;
            } else if (body is List) {
              count = body.length;
            } else if (body is Map) {
              final data = body['data'];
              final rawCount =
                  body['count'] ??
                  body['unread_count'] ??
                  (data is Map
                      ? (data['count'] ?? data['unread_count'])
                      : null);
              if (rawCount != null) {
                count = int.tryParse('$rawCount') ?? 0;
              } else if (data is List) {
                count = data.length;
              } else {
                count = parseNotificationsList(body).where(isUnread).length;
              }
            } else {
              count = 0;
            }
          }
        } else {
          final selectedMemberId = auth.isPatient
              ? int.tryParse('${auth.selectedMember?['id'] ?? ''}')
              : null;
          final response = await api.get(
            ApiEndpoints.notifications,
            queryParameters: {
              'scope': 'all',
              'days': 90,
              'limit': 200,
              if (selectedMemberId != null && selectedMemberId > 0)
                'member_id': selectedMemberId,
            },
            options: opts,
          );
          if ((response.statusCode ?? 500) < 400) {
            final list = parseNotificationsList(response.data);
            count = list.where(isUnread).length;
          }
        }

        if (_lastSessionKey == key) {
          unreadCount.value = count < 0 ? 0 : count;
          _hasLoaded = true;
        }
      } catch (_) {
        // Silent best-effort badge sync; never disturb primary screens.
      } finally {
        if (_inFlightKey == key) {
          _inFlightFetch = null;
          _inFlightKey = null;
        }
      }
    }();

    _inFlightFetch = future;
    return future;
  }

  static void setCount(int count) {
    final safe = count < 0 ? 0 : count;
    if (unreadCount.value != safe) {
      unreadCount.value = safe;
    }
    _hasLoaded = true;
  }

  static void increment() {
    unreadCount.value = unreadCount.value + 1;
  }

  static void reset() {
    _lastSessionKey = null;
    _hasLoaded = false;
    _inFlightFetch = null;
    _inFlightKey = null;
    unreadCount.value = 0;
  }
}
