import 'dart:async';

import 'package:dio/dio.dart' show Options;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:witte_dental_pms/core/constants/api_endpoints.dart';
import 'package:witte_dental_pms/core/controllers/network_controller.dart';
import 'package:witte_dental_pms/core/services/app_config.dart';
import 'package:witte_dental_pms/core/services/dio_service.dart';
import 'package:witte_dental_pms/core/services/firebase_service.dart';
import 'package:witte_dental_pms/core/utils/haptic_utils.dart';
import 'package:witte_dental_pms/features/shared/widgets/global_widgets.dart';

class VersionCheckService extends GetxController {
  final RxBool isChecking = false.obs;
  final RxBool updateRequired = false.obs;
  final RxBool maintenanceMode = false.obs;
  final RxBool updateAvailable = false.obs;
  final RxString minVersion = '1.0.0'.obs;
  final RxString latestVersion = '1.0.0'.obs;
  final RxString gateTitle = 'Update Required'.obs;
  final RxString gateMessage =
      'A newer version of Witte Dental PMS is required to continue.'.obs;
  final RxString storeUrl = ''.obs;

  bool get isBlocked => updateRequired.value || maintenanceMode.value;

  String get _platformParam {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => defaultTargetPlatform.name.toLowerCase(),
    };
  }

  Future<void> checkForUpdate({bool silent = true}) async {
    if (isChecking.value) return;

    // Evaluate Firebase Remote Config fallback first (if initialized)
    final remoteMaint = FirebaseService.getRemoteConfigValue(
      'app_maintenance_mode',
      false,
    );
    final remoteMin = FirebaseService.getRemoteConfigValue(
      'min_app_version',
      '',
    ).trim();
    if (remoteMaint) {
      maintenanceMode.value = true;
      gateTitle.value = 'Scheduled Maintenance';
      gateMessage.value = 'Witte Dental PMS is currently undergoing maintenance. Please try again shortly.';
    } else if (remoteMin.isNotEmpty &&
        !AppConfig.isVersionSupported(remoteMin)) {
      minVersion.value = remoteMin;
      updateRequired.value = true;
    }

    if (Get.isRegistered<NetworkController>() &&
        !Get.find<NetworkController>().isConnected) {
      return;
    }
    if (!Get.isRegistered<ApiServices>()) return;

    isChecking.value = true;
    try {
      final res = await Get.find<ApiServices>().get(
        ApiEndpoints.appVersion,
        queryParameters: {
          'platform': _platformParam,
          'version': AppConfig.version,
          'build': AppConfig.buildNumber,
        },
        options: Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
          validateStatus: (s) => s != null && s <= 500,
          extra: const {'suppressErrorPage': true},
        ),
      );

      final body = res.data;
      if (body is Map && body['data'] is Map) {
        final data = Map<String, dynamic>.from(body['data'] as Map);
        final serverMin = (data['min_version'] ?? '1.0.0').toString().trim();
        final serverLatest = (data['latest_version'] ?? serverMin)
            .toString()
            .trim();
        final forceFlag =
            data['update_required'] == true || data['force_update'] == true;
        final maintFlag = data['maintenance_mode'] == true;
        final clientTooOld = !AppConfig.isVersionSupported(serverMin);

        minVersion.value = serverMin;
        latestVersion.value = serverLatest;
        storeUrl.value = (data['store_url'] ?? '').toString().trim();
        updateAvailable.value = data['update_available'] == true;

        maintenanceMode.value = maintFlag || remoteMaint;
        updateRequired.value = forceFlag || clientTooOld;

        if ((data['title'] ?? '').toString().trim().isNotEmpty) {
          gateTitle.value = data['title'].toString().trim();
        }
        if ((data['message'] ?? '').toString().trim().isNotEmpty) {
          gateMessage.value = data['message'].toString().trim();
        }
      }
    } catch (e) {
      // Fail open on connectivity error so offline mode keeps functioning
      if (!silent) {
        dPrint('Version check skipped: $e');
      }
    } finally {
      isChecking.value = false;
    }
  }

  Future<void> launchStoreUpdate() async {
    HapticUtils.medium();
    final target = storeUrl.value.trim().isNotEmpty
        ? storeUrl.value.trim()
        : (_platformParam == 'ios'
              ? 'https://apps.apple.com'
              : 'https://play.google.com/store/apps/details?id=com.macincode.wittedental');
    final uri = Uri.tryParse(target);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
