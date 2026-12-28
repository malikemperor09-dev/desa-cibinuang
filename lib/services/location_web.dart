// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'location_types.dart';

Future<DeviceCoordinates> getPlatformCoordinates() async {
  final geo = html.window.navigator.geolocation;
  try {
    final pos = await geo.getCurrentPosition(
      enableHighAccuracy: true,
      timeout: const Duration(seconds: 10),
      maximumAge: const Duration(seconds: 60),
    );
    final coords = pos.coords;
    final lat = coords?.latitude?.toDouble();
    final lng = coords?.longitude?.toDouble();
    if (lat == null || lng == null) {
      throw const LocationException('Koordinat geolokasi browser kosong.');
    }
    return DeviceCoordinates(
      latitude: lat,
      longitude: lng,
      accuracyMeters: coords?.accuracy?.toDouble(),
    );
  } catch (e) {
    if (e is LocationException) rethrow;
    throw const LocationException(
      'Izin lokasi browser ditolak atau tidak tersedia (memerlukan HTTPS). Izinkan akses lokasi di browser Anda atau gunakan Scan QR Absensi.',
    );
  }
}
