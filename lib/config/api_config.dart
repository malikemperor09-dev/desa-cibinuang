/// Konfigurasi URL dasar backend API Desa Cibinuang.
///
/// Nilai default `http://localhost:3000` cocok untuk Flutter Web / Desktop.
/// Untuk Android Emulator, jalankan dengan:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
/// Untuk perangkat fisik / server produksi:
///   flutter run --dart-define=API_BASE_URL=https://api.cibinuang.desa.id
class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );

  static const Duration timeout = Duration(seconds: 12);
}
