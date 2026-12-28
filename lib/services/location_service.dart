import 'location_types.dart';
import 'location_io.dart' if (dart.library.html) 'location_web.dart' as impl;

export 'location_types.dart';

/// Membaca koordinat GPS perangkat nyata (Android LocationManager / Web W3C Geolocation).
class DeviceLocationService {
  static Future<DeviceCoordinates> getCurrentPosition() {
    return impl.getPlatformCoordinates();
  }
}
