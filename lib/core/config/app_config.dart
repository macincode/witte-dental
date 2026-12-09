// ignore_for_file: use_setters_to_change_properties

enum Environment { dev, staging, prod }

class AppConfig {
  static Environment _environment = Environment.dev;

  static Environment get environment => _environment;

  static void setEnvironment(Environment env) {
    _environment = env;
  }

  static String get baseUrl {
    switch (_environment) {
      case Environment.dev:
        return 'https://witteapp.macincode.com/api';
      case Environment.staging:
        return 'https://witteapp.macincode.com/api';
      case Environment.prod:
        return 'https://witteapp.macincode.com/api';
    }
  }

  static bool get isProduction => _environment == Environment.prod;
  static bool get enableLogging => _environment != Environment.prod;

  // Healthcare compliance settings
  static const int sessionTimeoutMinutes = 15;
  static const bool enableBiometricAuth = true;
  static const int maxLoginAttempts = 3;
}
