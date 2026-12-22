import 'dart:async';

import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../core/config/hive_config.dart';
import '../../../core/constants/storage_keys.dart';
import '../../auth/presentation/controllers/auth_controller.dart';

/// Coordinates per-role / per-user persistence and on-demand replay signals
/// for the interactive spotlight app tour.
class AppTourService {
  AppTourService._();

  static const String keyPrefix = 'app_tour_completed_';

  /// Reactive counter incremented when the user triggers a tour replay from
  /// the drawer or Profile & Security settings.
  static final RxInt replayNonce = 0.obs;
  static String? _pendingReplayKey;
  static bool isTourActive = false;

  static bool get _isSettingsBoxReady {
    try {
      return Hive.isBoxOpen(StorageKeys.settingsBox);
    } catch (_) {
      return false;
    }
  }

  /// Stable storage key scoped to user ID and role (plus staff category for Staff).
  static String tourKeyFor(AuthController auth) {
    final user = auth.currentUser;
    final userId = user?.id ?? 0;
    final roleId = user?.roleId ?? 0;
    final staffCat = auth.effectiveStaffCategoryId;
    if (staffCat != null) {
      return '$keyPrefix${roleId}_c${staffCat}_u$userId';
    }
    return '$keyPrefix${roleId}_u$userId';
  }

  /// Returns `true` when Hive settings are available and this user/role has
  /// not completed or skipped their guided app tour yet.
  static bool shouldAutoStart(AuthController auth) {
    if (!_isSettingsBoxReady || auth.currentUser == null) return false;
    final key = tourKeyFor(auth);
    try {
      return HiveConfig.settingsBox.get(key) != true;
    } catch (_) {
      return false;
    }
  }

  /// Consumes a queued replay signal (e.g. after navigating back to dashboard).
  static bool consumePendingReplay(AuthController auth) {
    if (_pendingReplayKey == null) return false;
    final expected = tourKeyFor(auth);
    if (_pendingReplayKey == expected) {
      _pendingReplayKey = null;
      return true;
    }
    return false;
  }

  static Future<void> markCompleted(String tourKey) async {
    if (!_isSettingsBoxReady) return;
    try {
      await HiveConfig.settingsBox.put(tourKey, true);
    } catch (_) {}
  }

  static Future<void> resetForAuth(AuthController auth) async {
    if (!_isSettingsBoxReady) return;
    try {
      await HiveConfig.settingsBox.delete(tourKeyFor(auth));
    } catch (_) {}
  }

  /// Requests the interactive tour to start on the current user's dashboard.
  ///
  /// If the user is currently on another route, navigates back to their role's
  /// dashboard and starts the tour as soon as it mounts/resumes.
  static void requestReplay(AuthController auth) {
    final key = tourKeyFor(auth);
    _pendingReplayKey = key;
    final dashboardRoute = auth.getDashboardRouteForCurrentUser();

    if (Get.currentRoute == dashboardRoute) {
      replayNonce.value++;
      return;
    }

    var foundInStack = false;
    Get.until((route) {
      if (route.settings.name == dashboardRoute) {
        foundInStack = true;
        return true;
      }
      return route.isFirst;
    });

    if (foundInStack && Get.currentRoute == dashboardRoute) {
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 320), () {
          replayNonce.value++;
        }),
      );
    } else {
      unawaited(Get.offAllNamed(dashboardRoute));
    }
  }
}
