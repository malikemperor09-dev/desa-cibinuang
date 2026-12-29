import 'camera_permission_types.dart';
import 'camera_permission_io.dart'
    if (dart.library.html) 'camera_permission_web.dart' as impl;

export 'camera_permission_types.dart';

class CameraPermissionService {
  static Future<CameraPermissionResult> ensureCameraPermission() =>
      impl.ensurePlatformCameraPermission();

  static Future<bool> openAppSettings() => impl.openPlatformAppSettings();
}
