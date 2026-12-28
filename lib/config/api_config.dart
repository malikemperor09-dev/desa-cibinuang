import 'package:flutter/foundation.dart';

/// Konfigurasi URL dasar backend API Desa Cibinuang.
///
/// Prioritas penentuan URL:
/// 1. `--dart-define=API_BASE_URL=...`
/// 2. Pada mode Release (Web & Android Production), otomatis mengarah ke
///    Backend Production HTTPS Supabase Edge Function (`https://jomwsdlosfwgvxmilopg.supabase.co/functions/v1/api`)
///    sehingga tidak pernah memanggil `localhost:3000`.
/// 3. Pada mode Debug lokal (`flutter run`), fallback ke `http://localhost:3000`.
class ApiConfig {
  static const String productionApiUrl =
      'https://jomwsdlosfwgvxmilopg.supabase.co/functions/v1/api';

  static const String productionApkDownloadUrl =
      'https://github.com/malikemperor09-dev/desa-cibinuang/releases/download/v1.0.0-latest/Desa-Cibinuang-v1.0.0.apk';

  static const String _definedBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String _definedApkUrl = String.fromEnvironment(
    'ANDROID_APK_URL',
    defaultValue: '',
  );

  static String get apkDownloadOverrideUrl {
    if (_definedApkUrl.trim().isNotEmpty) {
      return _definedApkUrl.trim();
    }
    if (kReleaseMode) {
      return productionApkDownloadUrl;
    }
    return '';
  }

  static String get baseUrl {
    if (_definedBaseUrl.trim().isNotEmpty) {
      return _definedBaseUrl.trim();
    }
    if (kReleaseMode) {
      return productionApiUrl;
    }
    if (kIsWeb) {
      final host = Uri.base.host.toLowerCase();
      if (host.isNotEmpty &&
          host != 'localhost' &&
          host != '127.0.0.1' &&
          host != '0.0.0.0') {
        return productionApiUrl;
      }
    }
    return 'http://localhost:3000';
  }

  static const Duration timeout = Duration(seconds: 15);
}
