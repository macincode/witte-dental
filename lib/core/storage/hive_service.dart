import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:witte_dental_pms/core/config/hive_config.dart';
import 'package:witte_dental_pms/core/constants/storage_keys.dart';
import 'package:witte_dental_pms/features/auth/data/models/admin_login_response.dart';

class HiveService {
  static const String authBoxName = 'authBox';
  static const String contextBoxName = 'tenantContextBox';

  Future<void> init() async {
    await Hive.initFlutter();

    if (!Hive.isBoxOpen(authBoxName)) {
      try {
        await Hive.openBox<AdminLoginResponse>(authBoxName);
      } catch (_) {
        // Recover gracefully if old Hive schema conflicts with updated adapters
        await Hive.deleteBoxFromDisk(authBoxName);
        await Hive.openBox<AdminLoginResponse>(authBoxName);
      }
    }
    if (!Hive.isBoxOpen(contextBoxName)) {
      await Hive.openBox<String>(contextBoxName);
    }
  }

  Future<void> saveAuthResponse(AdminLoginResponse response) async {
    final box = Hive.box<AdminLoginResponse>(authBoxName);
    await box.put('auth', response);

    await saveTenantContext(
      businesses: response.businesses,
      currentBusiness: response.currentBusiness,
      currentHospital: response.currentHospital,
      membersList: response.membersList,
    );
  }

  AdminLoginResponse? getAuthResponse() {
    if (!Hive.isBoxOpen(authBoxName)) return null;
    final box = Hive.box<AdminLoginResponse>(authBoxName);
    return box.get('auth');
  }

  Future<void> saveTenantContext({
    List<dynamic>? businesses,
    dynamic currentBusiness,
    dynamic currentHospital,
    List<dynamic>? membersList,
    Map<String, dynamic>? selectedMember,
  }) async {
    if (!Hive.isBoxOpen(contextBoxName)) return;
    final box = Hive.box<String>(contextBoxName);
    if (businesses != null) {
      await box.put('businesses', jsonEncode(businesses));
    }
    if (currentBusiness != null) {
      await box.put('current_business', jsonEncode(currentBusiness));
    }
    if (currentHospital != null) {
      await box.put('current_hospital', jsonEncode(currentHospital));
    }
    if (membersList != null) {
      await box.put('members_list', jsonEncode(membersList));
    }
    if (selectedMember != null) {
      await box.put('selected_member', jsonEncode(selectedMember));
    }
  }

  Future<void> saveUserProfile(Map<String, dynamic> profile) async {
    if (!Hive.isBoxOpen(contextBoxName)) return;
    await Hive.box<String>(
      contextBoxName,
    ).put('user_profile', jsonEncode(profile));
  }

  Map<String, dynamic>? getUserProfile() => _readJsonMap('user_profile');

  List<dynamic>? getBusinesses() => _readJsonList('businesses');
  Map<String, dynamic>? getCurrentBusiness() =>
      _readJsonMap('current_business');
  Map<String, dynamic>? getCurrentHospital() =>
      _readJsonMap('current_hospital');
  List<dynamic>? getMembersList() => _readJsonList('members_list');
  Map<String, dynamic>? getSelectedMember() => _readJsonMap('selected_member');

  int? getActiveBusinessId() {
    final biz = getCurrentBusiness();
    if (biz != null && biz['id'] != null) {
      return int.tryParse(biz['id'].toString());
    }
    final list = getBusinesses();
    if (list != null && list.isNotEmpty && list.first is Map) {
      return int.tryParse((list.first as Map)['id']?.toString() ?? '');
    }
    return null;
  }

  int? getActiveHospitalId() {
    final hosp = getCurrentHospital();
    if (hosp != null && hosp['id'] != null) {
      return int.tryParse(hosp['id'].toString());
    }
    final auth = getAuthResponse();
    if (auth?.data?.hospitalId != null) {
      return auth!.data!.hospitalId;
    }
    return null;
  }

  Map<String, dynamic>? _readJsonMap(String key) {
    if (!Hive.isBoxOpen(contextBoxName)) return null;
    final raw = Hive.box<String>(contextBoxName).get(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  List<dynamic>? _readJsonList(String key) {
    if (!Hive.isBoxOpen(contextBoxName)) return null;
    final raw = Hive.box<String>(contextBoxName).get(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List<dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAuthBox() async {
    if (Hive.isBoxOpen(authBoxName)) {
      await Hive.box<AdminLoginResponse>(authBoxName).clear();
    }
    if (Hive.isBoxOpen(contextBoxName)) {
      await Hive.box<String>(contextBoxName).clear();
    }
  }

  // Clear all app data on logout
  static Future<void> clearAllData() async {
    final onboardingCompleted = HiveConfig.settingsBox.get(
      'onboarding_completed',
    );
    final savedTheme = HiveConfig.settingsBox.get(StorageKeys.theme);
    final preservedTourEntries = <dynamic, dynamic>{
      for (final key in HiveConfig.settingsBox.keys)
        if (key is String && key.startsWith('app_tour_completed_'))
          key: HiveConfig.settingsBox.get(key),
    };
    await HiveConfig.settingsBox.clear();
    if (onboardingCompleted != null) {
      await HiveConfig.settingsBox.put(
        'onboarding_completed',
        onboardingCompleted,
      );
    }
    if (savedTheme != null) {
      await HiveConfig.settingsBox.put(StorageKeys.theme, savedTheme);
    }
    for (final entry in preservedTourEntries.entries) {
      await HiveConfig.settingsBox.put(entry.key, entry.value);
    }
    if (Hive.isBoxOpen(authBoxName)) {
      await Hive.box<AdminLoginResponse>(authBoxName).clear();
    }
    if (Hive.isBoxOpen(contextBoxName)) {
      await Hive.box<String>(contextBoxName).clear();
    }
  }

  // Settings operations (kept for onboarding check)
  static T? getSetting<T>(String key) {
    return HiveConfig.settingsBox.get(key) as T?;
  }

  static Future<void> saveSetting(String key, dynamic value) async {
    await HiveConfig.settingsBox.put(key, value);
  }
}
