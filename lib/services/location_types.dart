class DeviceCoordinates {
  final double latitude;
  final double longitude;
  final double? accuracyMeters;

  const DeviceCoordinates({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
  });
}

class LocationException implements Exception {
  final String message;
  const LocationException(this.message);

  @override
  String toString() => message;
}
