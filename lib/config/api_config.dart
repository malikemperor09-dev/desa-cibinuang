import 'package:flutter/foundation.dart';

/// Konfigurasi URL dasar backend API Desa Cibinuang.
///
/// Prioritas penentuan URL:
/// 1. `--dart-define=API_BASE_URL=...` (Wajib digunakan saat build produksi online)
/// 2. Pada Flutter Web produksi (bukan localhost), jika `API_BASE_URL` tidak diberikan,
///    otomatis menggunakan origin domain yang sama (`Uri.base.origin`) agar tidak
///    pernah mengarah ke `http://localhost:3000` di internet publik.
/// 3. Pada pengembangan lokal / emulator, fallback ke `http://localhost:3000`
///    (atau gunakan `--dart-define=API_BASE_URL=http://10.0.2.2:3000` di Android Emulator).
class ApiConfig {
  static const String _definedBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String apkDownloadOverrideUrl = String.fromEnvironment(
    'ANDROID_APK_URL',
    defaultValue: '',
  );

  static String get baseUrl {
    if (_definedBaseUrl.trim().isNotEmpty) {
      return _definedBaseUrl.trim();
    }
    if (kIsWeb) {
      final host = Uri.base.host.toLowerCase();
      if (host.isNotEmpty &&
          host != 'localhost' &&
          host != '127.0.0.1' &&
          host != '0.0.0.0') {
        return Uri.base.origin;
      }
    }
    return 'http://localhost:3000';
  }

  static const Duration timeout = Duration(seconds: 14);
}
