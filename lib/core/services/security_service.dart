import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:local_auth/local_auth.dart';
import 'package:witte_dental_pms/core/config/app_config.dart';
import 'package:witte_dental_pms/core/constants/storage_keys.dart';
import 'package:witte_dental_pms/core/services/offline_sync_service.dart';
import 'package:witte_dental_pms/core/services/version_check_service.dart';
import 'package:witte_dental_pms/core/storage/hive_service.dart';
import 'package:witte_dental_pms/features/auth/presentation/controllers/auth_controller.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class SecurityService extends GetxController with WidgetsBindingObserver {
  static const MethodChannel _securityChannel = MethodChannel(
    'com.macincode.wittedental/security',
  );
  static const Duration _backgroundRelockGrace = Duration(seconds: 30);

  final LocalAuthentication _localAuth = LocalAuthentication();

  final RxBool _biometricEnabled = false.obs;
  final RxBool _biometricSupported = false.obs;
  final RxString _biometricLabel = 'Biometric Lock'.obs;
  final RxBool _screenshotRestricted = true.obs;
  final RxInt _idleTimeoutMinutes = AppConfig.sessionTimeoutMinutes.obs;
  final RxBool _isLocked = false.obs;
  final RxBool _isAuthenticating = false.obs;
  final RxBool _isAppInBackground = false.obs;

  DateTime _lastActivityAt = DateTime.now();
  DateTime? _pausedAt;
  Timer? _idleTimer;

  bool get biometricEnabled => _biometricEnabled.value;
  bool get biometricSupported => _biometricSupported.value;
  String get biometricLabel => _biometricLabel.value;
  bool get screenshotRestricted => _screenshotRestricted.value;
  int get idleTimeoutMinutes => _idleTimeoutMinutes.value;
  bool get isLocked => _isLocked.value;
  bool get isAuthenticating => _isAuthenticating.value;
  bool get isAppInBackground => _isAppInBackground.value;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
    _startIdleWatchdog();
  }

  @override
  void onClose() {
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  Future<void> _loadSettings() async {
    _biometricEnabled.value =
        HiveService.getSetting<bool>(StorageKeys.biometricEnabled) ?? false;
    _screenshotRestricted.value =
        HiveService.getSetting<bool>(StorageKeys.screenshotRestricted) ?? true;
    _idleTimeoutMinutes.value =
        HiveService.getSetting<int>(StorageKeys.idleTimeoutMinutes) ??
        AppConfig.sessionTimeoutMinutes;

    await applyScreenshotRestriction(_screenshotRestricted.value);
    await refreshBiometricCapabilities();

    if (_biometricEnabled.value && _isUserAuthenticated()) {
      _isLocked.value = true;
    }
  }

  bool _isUserAuthenticated() {
    if (!Get.isRegistered<AuthController>()) return false;
    final auth = Get.find<AuthController>();
    return auth.token != null && auth.token!.isNotEmpty;
  }

  Future<void> refreshBiometricCapabilities() async {
    if (kIsWeb) {
      _biometricSupported.value = false;
      _biometricLabel.value = 'Unavailable on Web';
      return;
    }
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      final available = await _localAuth.getAvailableBiometrics();

      _biometricSupported.value = canCheck || isSupported;
      if (available.contains(BiometricType.face)) {
        _biometricLabel.value = 'Face / Biometric Unlock';
      } else if (available.contains(BiometricType.fingerprint) ||
          available.contains(BiometricType.strong)) {
        _biometricLabel.value = 'Fingerprint / Biometric Unlock';
      } else if (isSupported) {
        _biometricLabel.value = 'Device Screen Lock / Biometrics';
      } else {
        _biometricLabel.value = 'Not supported on this device';
      }
    } catch (e) {
      dPrint('Biometric capability check failed: $e');
      _biometricSupported.value = false;
    }
  }

  Future<bool> setBiometricEnabled(bool enable) async {
    if (!enable) {
      _biometricEnabled.value = false;
      _isLocked.value = false;
      await HiveService.saveSetting(StorageKeys.biometricEnabled, false);
      return true;
    }

    await refreshBiometricCapabilities();
    if (!_biometricSupported.value) {
      Get.snackbar(
        'Unavailable',
        'Biometric or device screen lock is not set up on this device.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    final verified = await _promptAuthentication(
      reason: 'Verify your identity to enable Biometric Unlock',
    );
    if (!verified) return false;

    _biometricEnabled.value = true;
    await HiveService.saveSetting(StorageKeys.biometricEnabled, true);
    return true;
  }

  Future<bool> authenticateToUnlock() async {
    if (!_isLocked.value) return true;
    final ok = await _promptAuthentication(
      reason: 'Unlock Witte Dental PMS to continue',
    );
    if (ok) {
      _isLocked.value = false;
      recordUserActivity();
    }
    return ok;
  }

  Future<bool> _promptAuthentication({required String reason}) async {
    if (_isAuthenticating.value) return false;
    _isAuthenticating.value = true;
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      final msg = switch (e.code) {
        LocalAuthExceptionCode.noBiometricsEnrolled =>
          'No fingerprint or face biometrics enrolled in device settings.',
        LocalAuthExceptionCode.noCredentialsSet =>
          'Please set a device PIN, pattern, or biometric lock first.',
        LocalAuthExceptionCode.noBiometricHardware =>
          'Biometric hardware is unavailable on this device.',
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          'Too many failed attempts. Try again or unlock using device PIN.',
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled => '',
        _ => 'Authentication failed (${e.code.name}).',
      };
      if (msg.isNotEmpty) {
        Get.snackbar(
          'Biometric Authentication',
          msg,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
      return false;
    } catch (e) {
      dPrint('Biometric auth error: $e');
      return false;
    } finally {
      _isAuthenticating.value = false;
    }
  }

  Future<void> setScreenshotRestricted(bool restricted) async {
    _screenshotRestricted.value = restricted;
    await HiveService.saveSetting(StorageKeys.screenshotRestricted, restricted);
    await applyScreenshotRestriction(restricted);
  }

  Future<void> applyScreenshotRestriction(bool restricted) async {
    if (kIsWeb) return;
    try {
      await _securityChannel.invokeMethod<bool>('setScreenshotRestriction', {
        'enabled': restricted,
      });
    } catch (e) {
      dPrint('Screenshot restriction channel failed: $e');
    }
  }

  Future<void> setIdleTimeoutMinutes(int minutes) async {
    _idleTimeoutMinutes.value = minutes;
    await HiveService.saveSetting(StorageKeys.idleTimeoutMinutes, minutes);
    recordUserActivity();
  }

  void recordUserActivity() {
    _lastActivityAt = DateTime.now();
  }

  void unlockAfterFreshLogin() {
    _isLocked.value = false;
    _pausedAt = null;
    recordUserActivity();
  }

  void _startIdleWatchdog() {
    _idleTimer?.cancel();
    _idleTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _evaluateSessionTimeout();
    });
  }

  void _evaluateSessionTimeout() {
    final timeoutMinutes = _idleTimeoutMinutes.value;
    if (timeoutMinutes <= 0 || !_isUserAuthenticated()) return;

    final elapsed = DateTime.now().difference(_lastActivityAt);
    if (elapsed >= Duration(minutes: timeoutMinutes)) {
      _forceIdleSignOut();
    }
  }

  Future<void> _forceIdleSignOut() async {
    if (!_isUserAuthenticated()) return;
    _isLocked.value = false;
    _lastActivityAt = DateTime.now();
    Get.snackbar(
      'Session Expired',
      'Signed out after ${_idleTimeoutMinutes.value} minutes of inactivity to protect patient privacy.',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 4),
    );
    await Get.find<AuthController>().logout();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _isAppInBackground.value = true;
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      _isAppInBackground.value = false;
      if (Get.isRegistered<VersionCheckService>()) {
        unawaited(Get.find<VersionCheckService>().checkForUpdate());
      }
      if (Get.isRegistered<OfflineSyncService>()) {
        unawaited(Get.find<OfflineSyncService>().syncPendingMutations());
      }
      final pausedAt = _pausedAt;
      _pausedAt = null;

      if (_isUserAuthenticated()) {
        final timeoutMinutes = _idleTimeoutMinutes.value;
        if (timeoutMinutes > 0 &&
            DateTime.now().difference(_lastActivityAt) >=
                Duration(minutes: timeoutMinutes)) {
          _forceIdleSignOut();
          return;
        }

        if (_biometricEnabled.value &&
            pausedAt != null &&
            DateTime.now().difference(pausedAt) >= _backgroundRelockGrace) {
          _isLocked.value = true;
        }
      }
    }
  }
}
