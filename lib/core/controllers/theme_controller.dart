import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/storage_keys.dart';
import '../storage/hive_service.dart';
import '../theme/app_theme.dart';

enum AppThemeMode { light, dark, pureDark, system }

class ThemeController extends GetxController {
  final Rx<AppThemeMode> _themeMode = AppThemeMode.pureDark.obs;

  AppThemeMode get currentThemeMode => _themeMode.value;

  bool get isPureDark => _themeMode.value == AppThemeMode.pureDark;

  ThemeMode get themeMode {
    switch (_themeMode.value) {
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
      case AppThemeMode.pureDark:
        return ThemeMode.dark;
      case AppThemeMode.system:
        return ThemeMode.system;
    }
  }

  ThemeData get activeDarkTheme =>
      isPureDark ? AppTheme.pureDarkTheme : AppTheme.darkTheme;

  @override
  void onInit() {
    super.onInit();
    _loadTheme();
  }

  void _loadTheme() {
    final savedTheme = HiveService.getSetting<String>(StorageKeys.theme);
    if (savedTheme != null) {
      _themeMode.value = AppThemeMode.values.firstWhere(
        (mode) => mode.name == savedTheme,
        orElse: () => AppThemeMode.pureDark,
      );
    }
  }

  void setThemeMode(AppThemeMode mode) {
    _themeMode.value = mode;
    HiveService.saveSetting(StorageKeys.theme, mode.name);
    Get.changeThemeMode(themeMode);
  }

  void toggleTheme() {
    switch (_themeMode.value) {
      case AppThemeMode.light:
        setThemeMode(AppThemeMode.dark);
        break;
      case AppThemeMode.dark:
        setThemeMode(AppThemeMode.pureDark);
        break;
      case AppThemeMode.pureDark:
        setThemeMode(AppThemeMode.system);
        break;
      case AppThemeMode.system:
        setThemeMode(AppThemeMode.light);
        break;
    }
  }
}
