import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:witte_dental_pms/features/auth/data/models/admin_login_response.dart';
import 'package:witte_dental_pms/features/auth/data/models/settings_access_model.dart';
import 'package:witte_dental_pms/features/auth/data/models/user_model.dart';

import '../constants/storage_keys.dart';

class HiveConfig {
  static const String _secureKeyStorageKey = 'hive_aes_key_v1';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static late Box _userBox;
  static late Box _settingsBox;
  static late Box _cacheBox;
  static late Box<String> _secureBox;

  static Future<void> init() async {
    await Hive.initFlutter();

    final encryptionKey = await _getOrCreateEncryptionKey();

    // Register adapters safely
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(AdminLoginResponseAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(UserAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(SettingsAccessAdapter());
    }

    // Open boxes without wiping persisted user preferences; recover only on corruption
    _userBox = await _openBoxSafely<dynamic>(StorageKeys.userBox);
    _settingsBox = await _openBoxSafely<dynamic>(StorageKeys.settingsBox);
    _cacheBox = await _openBoxSafely<dynamic>(StorageKeys.cacheBox);
    _secureBox = await _openBoxSafely<String>(
      StorageKeys.secureBox,
      encryptionCipher: HiveAesCipher(encryptionKey),
    );
  }

  static Future<Box<T>> _openBoxSafely<T>(
    String name, {
    HiveAesCipher? encryptionCipher,
  }) async {
    try {
      return await Hive.openBox<T>(name, encryptionCipher: encryptionCipher);
    } catch (_) {
      await Hive.deleteBoxFromDisk(name);
      return Hive.openBox<T>(name, encryptionCipher: encryptionCipher);
    }
  }

  static Future<List<int>> _getOrCreateEncryptionKey() async {
    try {
      final stored = await _secureStorage.read(key: _secureKeyStorageKey);
      if (stored != null && stored.isNotEmpty) {
        final decoded = base64Url.decode(stored);
        if (decoded.length == 32) {
          return decoded;
        }
      }
      final key = Hive.generateSecureKey();
      await _secureStorage.write(
        key: _secureKeyStorageKey,
        value: base64UrlEncode(key),
      );
      return key;
    } catch (_) {
      // Fallback only if platform secure storage is unavailable (e.g., headless tests)
      return Hive.generateSecureKey();
    }
  }

  // Getters for boxes
  static Box get userBox => _userBox;
  static Box get settingsBox => _settingsBox;
  static Box get cacheBox => _cacheBox;
  static Box<String> get secureBox => _secureBox;

  static Future<void> clearAllData() async {
    await _userBox.clear();
    await _settingsBox.clear();
    await _cacheBox.clear();
    await _secureBox.clear();
  }
}
