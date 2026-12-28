import 'package:flutter/services.dart';
import 'location_types.dart';

const MethodChannel _channel = MethodChannel('com.desacibinuang.app/location');

Future<DeviceCoordinates> getPlatformCoordinates() async {
  try {
    final res = await _channel.invokeMapMethod<String, dynamic>('getCurrentPosition');
    if (res == null || res['latitude'] == null || res['longitude'] == null) {
      throw const LocationException('Data koordinat GPS perangkat tidak diterima.');
    }
    return DeviceCoordinates(
      latitude: (res['latitude'] as num).toDouble(),
      longitude: (res['longitude'] as num).toDouble(),
      accuracyMeters: (res['accuracy'] as num?)?.toDouble(),
    );
  } on PlatformException catch (e) {
    throw LocationException(
      e.message ?? 'Gagal membaca sensor GPS perangkat Android (${e.code}).',
    );
  } on MissingPluginException {
    throw const LocationException(
      'Sensor GPS perangkat tidak tersedia pada platform ini. Silakan gunakan metode Scan QR Absensi.',
    );
  }
}
