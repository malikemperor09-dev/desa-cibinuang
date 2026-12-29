// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'camera_permission_types.dart';

Future<CameraPermissionResult> ensurePlatformCameraPermission() async {
  final isSecure = html.window.isSecureContext == true ||
      html.window.location.hostname == 'localhost' ||
      html.window.location.hostname == '127.0.0.1';
  if (!isSecure) {
    return const CameraPermissionResult(
      CameraAccessState.insecureContext,
      'Akses kamera browser membutuhkan koneksi aman HTTPS (Secure Context). Buka website melalui alamat resmi https://desa-cibinuang-resmi.web.app.',
    );
  }

  final mediaDevices = html.window.navigator.mediaDevices;
  if (mediaDevices == null) {
    return const CameraPermissionResult(
      CameraAccessState.unavailable,
      'Browser ini tidak mendukung akses kamera (navigator.mediaDevices tidak tersedia). Gunakan Google Chrome terbaru.',
    );
  }

  try {
    // Request rear camera (`environment`) first; fallback to any video camera on laptops/desktops
    html.MediaStream stream;
    try {
      stream = await mediaDevices.getUserMedia({
        'video': {
          'facingMode': {'ideal': 'environment'},
        },
        'audio': false,
      });
    } catch (_) {
      stream = await mediaDevices.getUserMedia({
        'video': true,
        'audio': false,
      });
    }

    // Immediately release preflight stream tracks so MobileScanner can bind cleanly without NotReadableError!
    for (final track in stream.getTracks()) {
      track.stop();
    }
    return const CameraPermissionResult(CameraAccessState.granted, 'Izin kamera browser diberikan.');
  } catch (e) {
    final errStr = e.toString();
    if (errStr.contains('NotAllowedError') || errStr.contains('PermissionDenied')) {
      return const CameraPermissionResult(
        CameraAccessState.permanentlyDenied,
        'Izin kamera ditolak di browser. Ketuk ikon gembok / pengaturan situs di bilah alamat Chrome, ubah Kamera menjadi "Izinkan (Allow)", lalu tekan Coba Lagi.',
      );
    }
    if (errStr.contains('NotReadableError') || errStr.contains('TrackStartError')) {
      return const CameraPermissionResult(
        CameraAccessState.cameraInUse,
        'Kamera sedang digunakan oleh aplikasi atau tab lain. Tutup aplikasi kamera/video lain lalu tekan Coba Lagi.',
      );
    }
    if (errStr.contains('NotFoundError') || errStr.contains('DevicesNotFound')) {
      return const CameraPermissionResult(
        CameraAccessState.unavailable,
        'Tidak ditemukan perangkat kamera pada komputer atau ponsel ini. Anda juga dapat memindai gambar file QR yang tersimpan di galeri.',
      );
    }
    return CameraPermissionResult(
      CameraAccessState.unavailable,
      'Kamera browser tidak dapat diakses ($errStr). Pastikan izin kamera aktif atau gunakan tombol Pindai dari Gambar File QR.',
    );
  }
}

Future<bool> openPlatformAppSettings() async {
  return false;
}
