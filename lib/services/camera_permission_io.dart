import 'dart:io';
import 'package:flutter/services.dart';
import 'camera_permission_types.dart';

const MethodChannel _camChannel = MethodChannel('com.desacibinuang.app/camera');

Future<CameraPermissionResult> ensurePlatformCameraPermission() async {
  if (!Platform.isAndroid) {
    return const CameraPermissionResult(CameraAccessState.granted, 'OK');
  }
  try {
    final res = await _camChannel.invokeMethod<String>('requestCameraPermission');
    switch (res) {
      case 'granted':
        return const CameraPermissionResult(CameraAccessState.granted, 'Izin kamera diberikan.');
      case 'unavailable':
        return const CameraPermissionResult(
          CameraAccessState.unavailable,
          'Perangkat ini tidak memiliki sensor kamera yang tersedia.',
        );
      case 'permanently_denied':
        return const CameraPermissionResult(
          CameraAccessState.permanentlyDenied,
          'Izin kamera ditolak secara permanen atau dicabut dari pengaturan perangkat. Tekan tombol "Buka Pengaturan Aplikasi" untuk mengizinkan akses kamera kembali.',
        );
      case 'denied':
      default:
        return const CameraPermissionResult(
          CameraAccessState.denied,
          'Izin kamera ditolak. Tekan "Izinkan Kamera & Coba Lagi" agar kamera belakang dapat memindai QR Code.',
        );
    }
  } on MissingPluginException {
    // Fallback in widget tests or non-Android host
    return const CameraPermissionResult(CameraAccessState.granted, 'OK');
  } catch (e) {
    return CameraPermissionResult(
      CameraAccessState.unavailable,
      'Gagal memeriksa izin kamera perangkat: $e',
    );
  }
}

Future<bool> openPlatformAppSettings() async {
  if (!Platform.isAndroid) return false;
  try {
    final ok = await _camChannel.invokeMethod<bool>('openAppSettings');
    return ok == true;
  } catch (_) {
    return false;
  }
}
