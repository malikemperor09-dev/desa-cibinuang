import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Kategori kondisi cuaca berdasarkan WMO Weather Code & status siang/malam Open-Meteo.
enum VillageWeatherCondition {
  clear,
  cloudy,
  rain,
  heavyRain,
}

class VillageWeatherData {
  final double temperatureC;
  final int humidityPercent;
  final double windSpeedKmh;
  final double precipitationMm;
  final int? precipitationProbabilityPercent;
  final int weatherCode;
  final bool isDay;
  final String updatedTimeLabel;
  final DateTime fetchedAt;

  const VillageWeatherData({
    required this.temperatureC,
    required this.humidityPercent,
    required this.windSpeedKmh,
    required this.precipitationMm,
    required this.precipitationProbabilityPercent,
    required this.weatherCode,
    required this.isDay,
    required this.updatedTimeLabel,
    required this.fetchedAt,
  });

  bool get isNight => !isDay;

  /// Klasifikasi kondisi cuaca murni dari WMO weather_code API Open-Meteo.
  VillageWeatherCondition get condition {
    // Hujan lebat / badai petir / shower deras:
    // 65: Heavy rain, 67: Heavy freezing rain, 82: Violent rain showers,
    // 95, 96, 99: Thunderstorm
    if (weatherCode == 65 ||
        weatherCode == 67 ||
        weatherCode == 82 ||
        weatherCode >= 95) {
      return VillageWeatherCondition.heavyRain;
    }

    // Hujan ringan - sedang / gerimis / shower:
    // 51, 53, 55, 56, 57 (Drizzle), 61, 63, 66 (Rain), 80, 81 (Rain showers)
    if ((weatherCode >= 51 && weatherCode <= 67) ||
        weatherCode == 80 ||
        weatherCode == 81) {
      return VillageWeatherCondition.rain;
    }

    // Berawan / berkabut:
    // 2: Partly cloudy, 3: Overcast, 45 & 48: Fog
    if (weatherCode == 2 ||
        weatherCode == 3 ||
        weatherCode == 45 ||
        weatherCode == 48) {
      return VillageWeatherCondition.cloudy;
    }

    // Cerah / cerah sebagian (0: Clear sky, 1: Mainly clear)
    return VillageWeatherCondition.clear;
  }

  /// Deskripsi Bahasa Indonesia akurat sesuai WMO Weather Interpretation Codes.
  String get conditionLabel {
    switch (weatherCode) {
      case 0:
        return isNight ? 'Malam Cerah' : 'Cerah';
      case 1:
        return isNight ? 'Cerah Berawan Malam' : 'Cerah Berawan';
      case 2:
        return 'Berawan Sebagian';
      case 3:
        return 'Mendung / Berawan Tebal';
      case 45:
      case 48:
        return 'Berkabut';
      case 51:
      case 53:
        return 'Gerimis Ringan';
      case 55:
      case 56:
      case 57:
        return 'Gerimis';
      case 61:
        return 'Hujan Ringan';
      case 63:
      case 66:
        return 'Hujan Sedang';
      case 65:
      case 67:
        return 'Hujan Lebat';
      case 80:
        return 'Hujan Lokal Ringan';
      case 81:
        return 'Hujan Lokal Sedang';
      case 82:
        return 'Hujan Deras';
      case 95:
        return 'Hujan Disertai Petir';
      case 96:
      case 99:
        return 'Badai Petir & Hujan Lebat';
      default:
        return isNight ? 'Kondisi Malam' : 'Berawan';
    }
  }
}

/// Pengelola state cuaca aktual Desa Cibinuang (terpisah dari UI halaman utama).
///
/// Menggunakan Open-Meteo Weather API pada koordinat Desa Cibinuang,
/// Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat (-6.9978426, 108.4732955).
/// Tidak pernah menyediakan angka palsu apabila API gagal diakses.
class WeatherService {
  static const double cibinuangLatitude = -6.9978426;
  static const double cibinuangLongitude = 108.4732955;

  static final WeatherController instance = WeatherController();
}

class WeatherController extends ChangeNotifier {
  VillageWeatherData? _data;
  bool _isLoading = false;
  String? _errorMessage;
  bool _initialized = false;

  VillageWeatherData? get data => _data;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasData => _data != null;

  /// Memastikan fetch pertama kali dijalankan sekali dan bisa di-refresh manual.
  Future<void> ensureLoaded() async {
    if (_initialized && (_data != null || _isLoading)) {
      // Segarkan otomatis jika data sudah lebih dari 15 menit
      if (_data != null &&
          DateTime.now().difference(_data!.fetchedAt).inMinutes >= 15) {
        await refresh();
      }
      return;
    }
    _initialized = true;
    await refresh();
  }

  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=${WeatherService.cibinuangLatitude}'
      '&longitude=${WeatherService.cibinuangLongitude}'
      '&current=temperature_2m,relative_humidity_2m,is_day,precipitation,rain,weather_code,wind_speed_10m'
      '&hourly=precipitation_probability'
      '&timezone=Asia%2FJakarta'
      '&forecast_days=1',
    );

    try {
      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Layanan cuaca merespons kode ${response.statusCode}.');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['current'] is! Map) {
        throw Exception('Format data cuaca Open-Meteo tidak dikenali.');
      }

      final current = Map<String, dynamic>.from(decoded['current'] as Map);
      final temp = (current['temperature_2m'] as num?)?.toDouble();
      final humidity = (current['relative_humidity_2m'] as num?)?.round();
      final wind = (current['wind_speed_10m'] as num?)?.toDouble();
      final precip = (current['precipitation'] as num?)?.toDouble() ??
          (current['rain'] as num?)?.toDouble() ??
          0.0;
      final code = (current['weather_code'] as num?)?.toInt();
      final isDayInt = (current['is_day'] as num?)?.toInt() ?? 1;
      final rawTime = current['time']?.toString() ?? '';

      if (temp == null || humidity == null || wind == null || code == null) {
        throw Exception('Parameter cuaca utama belum lengkap dari server.');
      }

      int? rainProbability;
      if (decoded['hourly'] is Map) {
        final hourly = Map<String, dynamic>.from(decoded['hourly'] as Map);
        final times = hourly['time'];
        final probs = hourly['precipitation_probability'];
        if (times is List && probs is List && times.isNotEmpty && probs.isNotEmpty) {
          final hourPrefix = rawTime.length >= 13 ? rawTime.substring(0, 13) : '';
          int matchedIndex = -1;
          for (int i = 0; i < times.length; i++) {
            final t = times[i]?.toString() ?? '';
            if (hourPrefix.isNotEmpty && t.startsWith(hourPrefix)) {
              matchedIndex = i;
              break;
            }
          }
          if (matchedIndex == -1) {
            final localHour = DateTime.now().hour;
            if (localHour < probs.length) {
              matchedIndex = localHour;
            }
          }
          if (matchedIndex >= 0 && matchedIndex < probs.length) {
            final val = probs[matchedIndex];
            if (val is num) {
              rainProbability = val.round();
            }
          }
        }
      }

      _data = VillageWeatherData(
        temperatureC: temp,
        humidityPercent: humidity,
        windSpeedKmh: wind,
        precipitationMm: precip,
        precipitationProbabilityPercent: rainProbability,
        weatherCode: code,
        isDay: isDayInt == 1,
        updatedTimeLabel: _formatIsoTimeLabel(rawTime),
        fetchedAt: DateTime.now(),
      );
      _errorMessage = null;
    } on TimeoutException {
      _errorMessage =
          'Permintaan data cuaca ke Open-Meteo melebihi batas waktu.';
    } catch (_) {
      _errorMessage =
          'Data cuaca aktual sedang tidak dapat diakses dari Open-Meteo.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _formatIsoTimeLabel(String raw) {
    // Format Open-Meteo contoh: "2026-12-28T15:30"
    if (raw.length >= 16 && raw.contains('T')) {
      final parts = raw.split('T');
      final datePart = parts[0];
      final timePart = parts[1].substring(0, 5);
      final dateTokens = datePart.split('-');
      if (dateTokens.length == 3) {
        const months = [
          '',
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'Mei',
          'Jun',
          'Jul',
          'Agu',
          'Sep',
          'Okt',
          'Nov',
          'Des',
        ];
        final monthIdx = int.tryParse(dateTokens[1]) ?? 0;
        final monthName =
            (monthIdx >= 1 && monthIdx <= 12) ? months[monthIdx] : dateTokens[1];
        return '${dateTokens[2]} $monthName ${dateTokens[0]}, $timePart WIB';
      }
      return '$timePart WIB';
    }
    return 'Baru saja diperbarui';
  }
}
