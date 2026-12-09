import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../storage/hive_service.dart';

class LanguageController extends GetxController {
  final RxString _currentLanguage = 'en'.obs;
  String get currentLanguage => _currentLanguage.value;

  @override
  void onInit() {
    super.onInit();
    _loadLanguage();
  }

  void _loadLanguage() {
    // Full localization is hidden; keep app locale consistently on English.
    _currentLanguage.value = 'en';
    HiveService.saveSetting('language', 'en');
    Get.updateLocale(const Locale('en', 'US'));
  }

  void changeLanguage(String languageCode) {
    _currentLanguage.value = languageCode;
    HiveService.saveSetting('language', languageCode);
    Get.updateLocale(
      languageCode == 'ta'
          ? const Locale('ta', 'IN')
          : const Locale('en', 'US'),
    );
  }

  void showLanguageDialog() {
    Get.dialog(
      AlertDialog(
        title: Text('select_language'.tr),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Text('🇺🇸'),
              title: const Text('English'),
              trailing: currentLanguage == 'en'
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                changeLanguage('en');
                Get.back();
              },
            ),
            ListTile(
              leading: const Text('🇮🇳'),
              title: const Text('தமிழ்'),
              trailing: currentLanguage == 'ta'
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                changeLanguage('ta');
                Get.back();
              },
            ),
          ],
        ),
      ),
    );
  }
}
