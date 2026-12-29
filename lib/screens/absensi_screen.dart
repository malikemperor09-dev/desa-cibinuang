import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/api_service.dart';
import '../services/camera_permission_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/page_transitions.dart';
import 'admin_dashboard_screen.dart';

class AbsensiScreen extends StatefulWidget {
  const AbsensiScreen({super.key});

  @override
  State<AbsensiScreen> createState() => _AbsensiScreenState();
}

class _AbsensiScreenState extends State<AbsensiScreen>
    with WidgetsBindingObserver {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _manualQrController = TextEditingController();

  bool _isLoggedIn = ApiService.isLoggedIn;
  bool _isLoggingIn = false;
  bool _isSubmitting = false;

  // Mode Presensi: 'qr' (Utama — QR Permanen + Sesi Kerja 12 Jam) | 'gps' (Legacy GPS + Swafoto)
  String _attendanceMethod = 'qr';

  // QR Scanner & Lifecycle State
  MobileScannerController? _scannerController;
  bool _isCameraActive = false;
  bool _isRequestingCamera = false;
  bool _isProcessingQr = false;
  CameraAccessState? _cameraAccessState;
  String? _cameraErrorMessage;
  _QrScanFeedback? _lastQrResult;

  // Status Sesi Kerja 12 Jam Milik Perangkat yang Login
  Map<String, dynamic>? _myWorkSessionInfo;
  int _activeSessionRemainingSec = 0;
  Timer? _workSessionTicker;

  // Data login perangkat desa
  String _namaPerangkat =
      ApiService.currentUser?['full_name']?.toString() ?? '';
  String _jabatanPerangkat =
      ApiService.currentUser?['jabatan']?.toString() ?? '';

  // Koordinat acuan Balai Desa Cibinuang & Koordinat GPS aktual perangkat
  String _officeName = 'Balai Desa Cibinuang';
  double? _deviceLat;
  double? _deviceLng;

  // Data Absensi GPS
  XFile? _photoFile;
  String? _photoName;
  bool _isCheckingLocation = false;
  bool _isLocationValid = false;
  String _locationStatus = 'Belum memverifikasi lokasi Balai Desa';
  List<Map<String, dynamic>> _riwayatAbsensi = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final office = ApiService.officeConfig;
    if (office != null) {
      _officeName = office['name']?.toString() ?? _officeName;
    }
    if (_isLoggedIn) {
      _loadHistory();
      _loadMyWorkSession();
    }
    _workSessionTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _activeSessionRemainingSec <= 0) return;
      setState(() => _activeSessionRemainingSec--);
      if (_activeSessionRemainingSec == 0) {
        _loadMyWorkSession();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _scannerController;
    if (ctrl == null || !_isCameraActive) return;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(ctrl.stop());
        break;
      case AppLifecycleState.resumed:
        unawaited(ctrl.start());
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _workSessionTicker?.cancel();
    _stopCameraScanner();
    _usernameController.dispose();
    _passwordController.dispose();
    _manualQrController.dispose();
    super.dispose();
  }

  Future<void> _loadMyWorkSession() async {
    try {
      final info = await ApiService.fetchMyWorkSession();
      if (!mounted) return;
      final active = info['active_work_session'] is Map
          ? Map<String, dynamic>.from(info['active_work_session'] as Map)
          : null;
      setState(() {
        _myWorkSessionInfo = info;
        _activeSessionRemainingSec =
            (active?['remaining_seconds'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // Abaikan saat offline sementara
    }
  }

  /// Meminta izin kamera secara eksplisit (Android runtime permission / Web getUserMedia HTTPS)
  /// sebelum menyalakan kamera belakang agar tidak macet hitam pada Android 12–15 maupun Chrome.
  Future<void> _startCameraScanner() async {
    if (_isRequestingCamera) return;
    _stopCameraScanner();

    setState(() {
      _isRequestingCamera = true;
      _cameraErrorMessage = null;
      _cameraAccessState = null;
      _lastQrResult = null;
    });

    final perm = await CameraPermissionService.ensureCameraPermission();
    if (!mounted) return;

    if (!perm.isGranted) {
      setState(() {
        _isRequestingCamera = false;
        _isCameraActive = false;
        _cameraAccessState = perm.state;
        _cameraErrorMessage = perm.message;
      });
      return;
    }

    final controller = MobileScannerController(
      autoStart: false,
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
    );

    setState(() {
      _scannerController = controller;
      _isCameraActive = true;
      _isRequestingCamera = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _scannerController != controller) return;
      try {
        await controller.start();
      } on MobileScannerException catch (err) {
        if (!mounted) return;
        setState(() {
          _cameraAccessState = err.errorCode == MobileScannerErrorCode.permissionDenied
              ? CameraAccessState.permanentlyDenied
              : CameraAccessState.unavailable;
          _cameraErrorMessage = _friendlyScannerError(err);
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _cameraAccessState = CameraAccessState.unavailable;
          _cameraErrorMessage =
              'Gagal menyalakan kamera (${e.toString()}). Pastikan kamera tidak sedang dipakai aplikasi lain.';
        });
      }
    });
  }

  String _friendlyScannerError(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return kIsWeb
            ? 'Izin kamera browser ditolak. Klik ikon gembok di sebelah kiri URL Chrome, ubah Kamera ke "Izinkan (Allow)", lalu tekan Coba Lagi.'
            : 'Izin kamera perangkat ditolak atau telah dicabut. Tekan "Buka Pengaturan Aplikasi" untuk memberikan izin kamera kembali.';
      case MobileScannerErrorCode.unsupported:
        return 'Pemindai kamera langsung tidak didukung pada perangkat ini. Gunakan tombol "Pindai dari Gambar File QR" di bawah.';
      default:
        return 'Kamera tidak tersedia atau sedang digunakan oleh aplikasi lain (${error.errorCode.name}). Tutup aplikasi kamera lain lalu coba kembali.';
    }
  }

  void _stopCameraScanner() {
    final ctrl = _scannerController;
    _scannerController = null;
    _isCameraActive = false;
    if (ctrl != null) {
      unawaited(ctrl.stop().whenComplete(ctrl.dispose));
    }
  }

  /// Memungkinkan perangkat desa memindai kartu QR PNG yang disimpan di HP miliknya!
  Future<void> _scanQrFromSavedImage() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      if (kIsWeb) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pada versi Web, silakan arahkan kartu QR ke Kamera Pemindai.',
            ),
            backgroundColor: AppTheme.statusInfo,
          ),
        );
        return;
      }
      final tempCtrl = MobileScannerController(autoStart: false);
      try {
        final capture = await tempCtrl.analyzeImage(picked.path);
        if (capture != null && capture.barcodes.isNotEmpty) {
          final raw = capture.barcodes.first.rawValue;
          if (raw != null && raw.trim().isNotEmpty) {
            await _processScannedQrToken(raw);
            return;
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ditemukan QR Code valid pada gambar yang dipilih.'),
            backgroundColor: AppTheme.statusWarning,
          ),
        );
      } finally {
        await tempCtrl.dispose();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membaca gambar QR: $e'),
          backgroundColor: AppTheme.statusDanger,
        ),
      );
    }
  }

  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Username dan kata sandi wajib diisi.'),
          backgroundColor: AppTheme.statusWarning,
        ),
      );
      return;
    }

    setState(() => _isLoggingIn = true);
    try {
      final data =
          await ApiService.login(username: username, password: password);
      final user = Map<String, dynamic>.from(data['user'] as Map);
      final office = data['office'] is Map
          ? Map<String, dynamic>.from(data['office'] as Map)
          : null;
      if (!mounted) return;
      setState(() {
        _isLoggedIn = true;
        _isLoggingIn = false;
        _namaPerangkat = user['full_name']?.toString() ?? '';
        _jabatanPerangkat = user['jabatan']?.toString() ?? '';
        if (office != null) {
          _officeName = office['name']?.toString() ?? _officeName;
        }
      });
      _loadHistory();
      _loadMyWorkSession();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoggingIn = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppTheme.statusDanger,
        ),
      );
    }
  }

  Future<void> _loadHistory() async {
    try {
      final rows = await ApiService.fetchAbsensiHistory();
      if (!mounted) return;
      setState(() {
        _riwayatAbsensi = rows;
      });
    } catch (_) {
      // Riwayat opsional saat initial load
    }
  }

  /// Memvalidasi token QR ke backend dan memetakan seluruh 7 status resmi:
  /// Berhasil, QR kedaluwarsa, Sesi belum aktif, Sudah melakukan absensi,
  /// Akun tidak memiliki izin, QR tidak valid, dan Koneksi bermasalah.
  Future<void> _processScannedQrToken(String rawToken) async {
    final cleanToken = rawToken.trim();
    if (cleanToken.isEmpty || _isProcessingQr) return;

    setState(() {
      _isProcessingQr = true;
      _lastQrResult = null;
    });

    if (_isCameraActive) {
      _stopCameraScanner();
    }

    try {
      final created = await ApiService.scanQrAbsensi(qrToken: cleanToken);
      if (!mounted) return;
      _manualQrController.clear();
      setState(() {
        _isProcessingQr = false;
        _lastQrResult = _QrScanFeedback(
          isSuccess: true,
          title: 'Presensi QR Berhasil Dicatat',
          statusBadge: created['status_kehadiran']?.toString() ?? 'Berhasil',
          message:
              '${created['judul_sesi'] ?? 'Presensi Perangkat Desa'}\n'
              'Nama: ${created['full_name'] ?? _namaPerangkat}\n'
              'Mulai Sesi: ${created['waktu_mulai'] ?? created['waktu_absen'] ?? '-'}\n'
              'Berakhir Sesi: ${created['waktu_berakhir'] ?? '-'}',
          icon: Icons.check_circle_outline_rounded,
          accentColor: AppTheme.statusSuccess,
          bgColor: AppTheme.statusSuccessBg,
        );
      });
      _loadHistory();
      _loadMyWorkSession();
    } on ApiException catch (e) {
      if (!mounted) return;
      final errCode = e.code ?? '';
      String title = 'QR Code Tidak Valid';
      String badge = 'QR Tidak Valid';
      IconData icon = Icons.qr_code_rounded;
      Color accent = AppTheme.statusDanger;
      Color bg = AppTheme.statusDangerBg;

      if (errCode == 'QR_OWNER_MISMATCH') {
        title = 'QR Milik Perangkat Lain (Identitas Tidak Cocok)';
        badge = 'Bukan Pemilik QR';
        icon = Icons.person_off_outlined;
        accent = AppTheme.statusDanger;
        bg = AppTheme.statusDangerBg;
      } else if (errCode == 'QR_DISABLED') {
        title = 'QR Code Sedang Nonaktif';
        badge = 'QR Nonaktif';
        icon = Icons.block_rounded;
        accent = AppTheme.statusDanger;
        bg = AppTheme.statusDangerBg;
      } else if (errCode == 'QR_EXPIRED' || e.statusCode == 410) {
        title = 'QR Code Kedaluwarsa';
        badge = 'QR Kedaluwarsa';
        icon = Icons.timer_off_outlined;
        accent = AppTheme.statusWarning;
        bg = AppTheme.statusWarningBg;
      } else if (errCode == 'SESSION_NOT_ACTIVE') {
        title = 'Sesi Absensi Belum Aktif';
        badge = 'Sesi Belum Aktif';
        icon = Icons.schedule_rounded;
        accent = AppTheme.statusInfo;
        bg = AppTheme.statusInfoBg;
      } else if (errCode == 'ALREADY_ATTENDED' || e.statusCode == 409) {
        title = 'Sudah Melakukan Absensi';
        badge = 'Sudah Absen';
        icon = Icons.task_alt_rounded;
        accent = AppTheme.statusInfo;
        bg = AppTheme.statusInfoBg;
      } else if (errCode == 'NO_PERMISSION' ||
          e.statusCode == 403 ||
          e.statusCode == 401) {
        title = 'Akun Tidak Memiliki Izin';
        badge = 'Tidak Diizinkan';
        icon = Icons.lock_person_outlined;
        accent = AppTheme.statusDanger;
        bg = AppTheme.statusDangerBg;
      } else if (errCode == 'NETWORK_ERROR' ||
          errCode == 'NETWORK_TIMEOUT' ||
          e.statusCode == 0 ||
          e.statusCode == 408) {
        title = 'Koneksi Bermasalah';
        badge = 'Gangguan Jaringan';
        icon = Icons.wifi_off_rounded;
        accent = AppTheme.statusWarning;
        bg = AppTheme.statusWarningBg;
      }

      setState(() {
        _isProcessingQr = false;
        _lastQrResult = _QrScanFeedback(
          isSuccess: false,
          title: title,
          statusBadge: badge,
          message: e.message,
          icon: icon,
          accentColor: accent,
          bgColor: bg,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessingQr = false;
        _lastQrResult = _QrScanFeedback(
          isSuccess: false,
          title: 'Koneksi Bermasalah',
          statusBadge: 'Gangguan Jaringan',
          message: e.toString(),
          icon: Icons.wifi_off_rounded,
          accentColor: AppTheme.statusWarning,
          bgColor: AppTheme.statusWarningBg,
        );
      });
    }
  }

  // ==================== METODE LEGACY: GPS NYATA PERANGKAT + SWAFOTO ====================
  Future<void> _verifyLocation() async {
    setState(() {
      _isCheckingLocation = true;
      _locationStatus = 'Membaca koordinat GPS perangkat & memvalidasi ke server...';
    });

    try {
      final pos = await DeviceLocationService.getCurrentPosition();
      _deviceLat = pos.latitude;
      _deviceLng = pos.longitude;
      final result = await ApiService.verifyLocation(
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
      if (!mounted) return;
      setState(() {
        _isCheckingLocation = false;
        _isLocationValid = result['lokasi_valid'] == true;
        _locationStatus = result['pesan']?.toString() ?? 'Verifikasi selesai.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCheckingLocation = false;
        _isLocationValid = false;
        _locationStatus = e.toString();
      });
    }
  }

  Future<void> _takeSelfie() async {
    final ImagePicker picker = ImagePicker();
    XFile? image;

    try {
      image = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
    } catch (_) {
      image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
    }

    if (image != null) {
      setState(() {
        _photoFile = image;
        _photoName = image!.name;
      });
    }
  }

  Future<void> _submitGpsAbsensi(String jenisAbsen) async {
    if (!_isLocationValid || _deviceLat == null || _deviceLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Silakan verifikasi lokasi GPS perangkat Anda terlebih dahulu!'),
          backgroundColor: AppTheme.statusWarning,
        ),
      );
      return;
    }

    if (_photoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Wajib mengambil foto kamera selfie bukti kehadiran!'),
          backgroundColor: AppTheme.statusWarning,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final created = await ApiService.submitAbsensi(
        jenis: jenisAbsen,
        latitude: _deviceLat!,
        longitude: _deviceLng!,
        foto: _photoFile!,
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _photoFile = null;
        _photoName = null;
      });
      _loadHistory();

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          icon: Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppTheme.statusSuccessBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: AppTheme.statusSuccess,
              size: 36,
            ),
          ),
          title: Text(
            'Absensi $jenisAbsen Berhasil',
            style: AppTheme.cardTitle(size: 19, color: AppTheme.forestGreen),
          ),
          content: Text(
            'Nama: ${created['full_name'] ?? _namaPerangkat}\n'
            'Jabatan: ${created['jabatan'] ?? _jabatanPerangkat}\n'
            'Waktu Server: ${created['waktu_absen'] ?? '-'}\n'
            'Jarak: ${created['jarak_meter'] ?? 0} meter dari $_officeName',
            style: AppTheme.body(size: 13.8, color: AppTheme.inkPrimary),
          ),
          actions: [
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
              onPressed: () => Navigator.pop(context),
              child: const Text('Selesai'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppTheme.statusDanger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 920;

    return AppScaffold(
      currentRouteKey: 'absensi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeaderBanner(
            category: 'Sistem Internal Aparatur Desa',
            title: 'Presensi Perangkat Desa Cibinuang',
            subtitle:
                'Pindai QR Code sesi aktif yang ditampilkan di Balai Desa atau gunakan presensi GPS & swafoto.',
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: width < 600 ? 26 : 40),
            child: ContentContainer(
              child: _isLoggedIn
                  ? _buildAbsensiWorkspace(isDesktop)
                  : _buildLoginForm(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.white,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.borderSubtle),
            boxShadow: AppTheme.softShadow(),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  height: 4,
                  color: AppTheme.forestGreen,
                ),
                Padding(
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            padding: const EdgeInsets.all(4.5),
                            decoration: BoxDecoration(
                              color: AppTheme.cream,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusSm),
                              border: Border.all(color: AppTheme.borderSubtle),
                            ),
                            child: Image.asset(
                              AppTheme.navbarLogoAsset,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Otentikasi Aparatur',
                                  style: AppTheme.eyebrow(
                                    size: 11.5,
                                    color: AppTheme.warmSandDark,
                                  ),
                                ),
                                Text(
                                  'Login Perangkat Desa',
                                  style: AppTheme.cardTitle(
                                    size: 19,
                                    color: AppTheme.inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Masuk menggunakan Username atau NIPD untuk memindai QR Code Presensi Harian Balai Desa Cibinuang.',
                        style: AppTheme.body(
                            size: 13.5, color: AppTheme.inkSecondary),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _usernameController,
                        style:
                            AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Username / NIPD',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        onSubmitted: (_) => _login(),
                        style:
                            AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Kata Sandi',
                          prefixIcon: Icons.lock_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          style: AppTheme.primaryButtonStyle(),
                          onPressed: _isLoggingIn ? null : _login,
                          icon: _isLoggingIn
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.white,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 18),
                          label: const Text('Masuk & Buka Presensi'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.sageGreen,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSm),
                          border: Border.all(color: AppTheme.sageBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              size: 18,
                              color: AppTheme.forestGreen,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Gunakan akun resmi perangkat desa Anda. Hubungi Administrator Balai Desa apabila membutuhkan reset kata sandi.',
                                style: AppTheme.caption(
                                  size: 12,
                                  color: AppTheme.forestGreen,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAbsensiWorkspace(bool isDesktop) {
    final profileBar = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.forestGreen,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: AppTheme.warmSand,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _namaPerangkat,
                      style: AppTheme.cardTitle(
                          size: 16.5, color: AppTheme.inkPrimary),
                    ),
                    Text(
                      _jabatanPerangkat,
                      style: AppTheme.caption(
                          size: 13, color: AppTheme.inkSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onPressed: () {
                  _stopCameraScanner();
                  Navigator.pushReplacement(
                    context,
                    smoothPageRoute(const AdminDashboardScreen()),
                  );
                },
                icon: const Icon(Icons.space_dashboard_outlined, size: 17),
                label: Text(
                  ApiService.isAdmin ? 'Kelola QR & Admin' : 'Dashboard',
                ),
              ),
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  borderColor: AppTheme.statusDanger,
                  foregroundColor: AppTheme.statusDanger,
                ),
                onPressed: () {
                  _stopCameraScanner();
                  ApiService.clearSession();
                  setState(() {
                    _isLoggedIn = false;
                    _isLocationValid = false;
                    _photoFile = null;
                    _photoName = null;
                    _lastQrResult = null;
                    _riwayatAbsensi = [];
                    _usernameController.clear();
                    _passwordController.clear();
                  });
                },
                icon: const Icon(Icons.logout_rounded, size: 17),
                label: const Text('Keluar'),
              ),
            ],
          ),
        ],
      ),
    );

    final mainAttendanceCard = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _methodChip(
                keyName: 'qr',
                icon: Icons.qr_code_scanner_rounded,
                label: 'Scan QR Absensi',
              ),
              _methodChip(
                keyName: 'gps',
                icon: Icons.gps_fixed_rounded,
                label: 'Presensi GPS & Selfie',
              ),
            ],
          ),
          const Divider(height: 26),
          if (_attendanceMethod == 'qr')
            _buildQrScannerPanel()
          else
            _buildGpsSelfiePanel(),
        ],
      ),
    );

    final historyCard = _buildHistoryCard();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        profileBar,
        const SizedBox(height: 22),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: mainAttendanceCard),
              const SizedBox(width: 24),
              Expanded(flex: 5, child: historyCard),
            ],
          )
        else ...[
          mainAttendanceCard,
          const SizedBox(height: 22),
          historyCard,
        ],
      ],
    );
  }

  Widget _methodChip({
    required String keyName,
    required IconData icon,
    required String label,
  }) {
    final active = _attendanceMethod == keyName;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () {
        if (keyName != 'qr') _stopCameraScanner();
        setState(() => _attendanceMethod = keyName);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppTheme.forestGreen : AppTheme.cream,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          border: Border.all(
            color: active ? AppTheme.forestGreen : AppTheme.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? AppTheme.warmSand : AppTheme.forestGreen,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTheme.label(
                size: 13,
                color: active ? AppTheme.white : AppTheme.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== PANEL 1: SCAN QR CODE PERMANEN PERANGKAT DESA ====================
  String _fmtDuration(int sec) {
    final h = (sec ~/ 3600).toString().padLeft(2, '0');
    final m = ((sec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Widget _buildQrScannerPanel() {
    final activeSes = _myWorkSessionInfo?['active_work_session'] is Map
        ? Map<String, dynamic>.from(
            _myWorkSessionInfo!['active_work_session'] as Map)
        : null;
    final durasiKonfig = _myWorkSessionInfo?['durasi_sesi_jam'] ?? 12;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pemindai Kartu QR Permanen Perangkat Desa',
          style: AppTheme.cardTitle(size: 18.5, color: AppTheme.forestGreen),
        ),
        const SizedBox(height: 6),
        Text(
          'Pindai kartu QR unik permanen milik Anda sendiri untuk mencatat kehadiran dan memulai Sesi Kerja $durasiKonfig Jam. QR Anda tetap sama dan dapat digunakan kembali pada sesi kerja berikutnya.',
          style: AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
        ),
        const SizedBox(height: 16),

        // Indikator Sesi Kerja 12 Jam Milik Perangkat yang Sedang Login
        if (activeSes != null && _activeSessionRemainingSec > 0)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.statusSuccessBg,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                  color: AppTheme.statusSuccess.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_rounded,
                        color: AppTheme.statusSuccess, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sesi Kerja Anda Sedang Aktif (${activeSes['session_uid']})',
                        style: AppTheme.cardTitle(
                            size: 14.5, color: AppTheme.statusSuccess),
                      ),
                    ),
                    Text(
                      _fmtDuration(_activeSessionRemainingSec),
                      style: AppTheme.heading(
                          size: 16,
                          color: AppTheme.forestGreen,
                          weight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Mulai Kerja: ${activeSes['waktu_mulai']}  •  Berakhir Sesi: ${activeSes['waktu_berakhir']}',
                  style:
                      AppTheme.caption(size: 12, color: AppTheme.inkPrimary),
                ),
              ],
            ),
          ),

        // Status Feedback Hasil Scan (7 Status Resmi)
        if (_lastQrResult != null) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _lastQrResult!.bgColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: _lastQrResult!.accentColor.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      _lastQrResult!.icon,
                      color: _lastQrResult!.accentColor,
                      size: 22,
                    ),
                    Text(
                      _lastQrResult!.title,
                      style: AppTheme.cardTitle(
                        size: 15.5,
                        color: _lastQrResult!.accentColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _lastQrResult!.message,
                  style: AppTheme.body(
                    size: 13.2,
                    color: AppTheme.inkPrimary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_isProcessingQr)
          const LoadingStatePanel(
            label: 'Memvalidasi token QR dan mencatat kehadiran ke server...',
          )
        else if (_isCameraActive && _scannerController != null)
          Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                child: SizedBox(
                  height: 290,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _scannerController!,
                        onDetect: (capture) {
                          for (final barcode in capture.barcodes) {
                            final raw = barcode.rawValue;
                            if (raw != null && raw.trim().isNotEmpty) {
                              _processScannedQrToken(raw);
                              break;
                            }
                          }
                        },
                        errorBuilder: (context, error, _) {
                          final msg = _friendlyScannerError(error);
                          return Container(
                            color: AppTheme.deepForest,
                            padding: const EdgeInsets.all(20),
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.no_photography_outlined,
                                  color: AppTheme.warmSand,
                                  size: 38,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Kamera Tidak Dapat Diakses',
                                  style: AppTheme.cardTitle(
                                    size: 16,
                                    color: AppTheme.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  msg,
                                  style: AppTheme.caption(
                                    size: 12.2,
                                    color: AppTheme.sageGreen,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    ElevatedButton.icon(
                                      style: AppTheme.warmSandButtonStyle(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                      ),
                                      onPressed: _startCameraScanner,
                                      icon: const Icon(Icons.refresh_rounded,
                                          size: 16),
                                      label: const Text('Coba Lagi'),
                                    ),
                                    if (!kIsWeb)
                                      OutlinedButton.icon(
                                        style: AppTheme.secondaryOutlineStyle(
                                          borderColor: AppTheme.white,
                                          foregroundColor: AppTheme.white,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                        ),
                                        onPressed: CameraPermissionService
                                            .openAppSettings,
                                        icon: const Icon(
                                            Icons.settings_outlined,
                                            size: 16),
                                        label:
                                            const Text('Pengaturan Aplikasi'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      // Bingkai bidik QR
                      Center(
                        child: Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMd),
                            border: Border.all(
                              color: AppTheme.warmSand,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(),
                    onPressed: () => _scannerController?.switchCamera(),
                    icon: const Icon(Icons.cameraswitch_outlined, size: 17),
                    label: const Text('Ganti Kamera'),
                  ),
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      borderColor: AppTheme.statusDanger,
                      foregroundColor: AppTheme.statusDanger,
                    ),
                    onPressed: () => setState(_stopCameraScanner),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Tutup Kamera'),
                  ),
                ],
              ),
            ],
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            decoration: BoxDecoration(
              color: AppTheme.sageGreen.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.sageBorder),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: const BoxDecoration(
                    color: AppTheme.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 36,
                    color: AppTheme.forestGreen,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Siap Memindai QR Presensi',
                  style:
                      AppTheme.cardTitle(size: 16.5, color: AppTheme.inkPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Tekan tombol di bawah untuk membuka pemindai kamera Android atau Web.',
                  style:
                      AppTheme.caption(size: 13, color: AppTheme.inkSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: AppTheme.primaryButtonStyle(),
                    onPressed:
                        _isRequestingCamera ? null : _startCameraScanner,
                    icon: _isRequestingCamera
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.white,
                            ),
                          )
                        : const Icon(Icons.camera_alt_outlined, size: 19),
                    label: Text(
                      _isRequestingCamera
                          ? 'Meminta Izin & Menyiapkan Kamera Belakang...'
                          : 'Buka Kamera Pemindai QR',
                    ),
                  ),
                ),
                if (!kIsWeb) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: AppTheme.secondaryOutlineStyle(),
                      onPressed: _scanQrFromSavedImage,
                      icon: const Icon(Icons.image_search_rounded, size: 18),
                      label: const Text('Pindai Kartu QR dari Galeri HP'),
                    ),
                  ),
                ],
              ],
            ),
          ),

        if (_cameraErrorMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.statusWarningBg,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                  color: AppTheme.statusWarning.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.videocam_off_outlined,
                        color: AppTheme.statusWarning, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Akses Kamera Membutuhkan Tindakan',
                        style: AppTheme.cardTitle(
                            size: 14.5, color: AppTheme.statusWarning),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _cameraErrorMessage!,
                  style: AppTheme.body(size: 13, color: AppTheme.inkPrimary),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: AppTheme.primaryButtonStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 9),
                      ),
                      onPressed: _startCameraScanner,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Izinkan Kamera & Coba Lagi'),
                    ),
                    if (!kIsWeb &&
                        (_cameraAccessState ==
                                CameraAccessState.permanentlyDenied ||
                            _cameraAccessState == CameraAccessState.denied))
                      OutlinedButton.icon(
                        style: AppTheme.secondaryOutlineStyle(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 9),
                        ),
                        onPressed: CameraPermissionService.openAppSettings,
                        icon: const Icon(Icons.settings_outlined, size: 16),
                        label: const Text('Buka Pengaturan Aplikasi'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Fallback jika izin kamera ditolak atau kamera perangkat bermasalah
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          title: Text(
            'Kendala izin kamera? Gunakan input token QR darurat',
            style: AppTheme.label(size: 12.5, color: AppTheme.inkSecondary),
          ),
          children: [
            const SizedBox(height: 6),
            TextField(
              controller: _manualQrController,
              onSubmitted: _processScannedQrToken,
              style: AppTheme.body(size: 13.5, color: AppTheme.inkPrimary),
              decoration: AppTheme.inputDecoration(
                label: 'Tempel Token QR Sesi Aktif',
                hint: 'CBNQR.SES-...',
                prefixIcon: Icons.vpn_key_outlined,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(),
                onPressed: () =>
                    _processScannedQrToken(_manualQrController.text),
                icon: const Icon(Icons.verified_outlined, size: 17),
                label: const Text('Validasi Token Kehadiran'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==================== PANEL 2: PRESENSI GPS + SELFIE (DIPERTAHANKAN) ====================
  Widget _buildGpsSelfiePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '1. Verifikasi Radius Lokasi GPS Balai Desa',
          style: AppTheme.cardTitle(size: 14.5, color: AppTheme.inkPrimary),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _isLocationValid
                ? AppTheme.statusSuccessBg
                : AppTheme.statusWarningBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            border: Border.all(
              color: (_isLocationValid
                      ? AppTheme.statusSuccess
                      : AppTheme.statusWarning)
                  .withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Icon(
                _isLocationValid
                    ? Icons.verified_outlined
                    : Icons.my_location_rounded,
                color: _isLocationValid
                    ? AppTheme.statusSuccess
                    : AppTheme.statusWarning,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _locationStatus,
                  style: AppTheme.body(
                    size: 13,
                    color: _isLocationValid
                        ? AppTheme.statusSuccess
                        : AppTheme.statusWarning,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: AppTheme.secondaryOutlineStyle(),
          onPressed: _isCheckingLocation ? null : _verifyLocation,
          icon: _isCheckingLocation
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.forestGreen,
                  ),
                )
              : const Icon(Icons.gps_fixed_rounded, size: 17),
          label: const Text('Verifikasi Koordinat GPS Sekarang'),
        ),
        const SizedBox(height: 22),
        Text(
          '2. Bukti Swafoto Kehadiran (Kamera)',
          style: AppTheme.cardTitle(size: 14.5, color: AppTheme.inkPrimary),
        ),
        const SizedBox(height: 10),
        InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          onTap: _takeSelfie,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            decoration: BoxDecoration(
              color: _photoName != null ? AppTheme.sageGreen : AppTheme.cream,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: _photoName != null
                    ? AppTheme.forestGreen
                    : AppTheme.borderSubtle,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  _photoName != null
                      ? Icons.check_circle_rounded
                      : Icons.photo_camera_outlined,
                  size: 32,
                  color: AppTheme.forestGreen,
                ),
                const SizedBox(height: 8),
                Text(
                  _photoName ?? 'Ketuk untuk Mengambil Swafoto Kehadiran',
                  style: AppTheme.body(
                    size: 13.5,
                    color: AppTheme.inkPrimary,
                    weight:
                        _photoName != null ? FontWeight.w600 : FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: AppTheme.primaryButtonStyle(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed:
                    _isSubmitting ? null : () => _submitGpsAbsensi('MASUK'),
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Absen Masuk'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                style: AppTheme.warmSandButtonStyle(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed:
                    _isSubmitting ? null : () => _submitGpsAbsensi('PULANG'),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Absen Pulang'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Riwayat Kehadiran Anda',
                style:
                    AppTheme.cardTitle(size: 17, color: AppTheme.forestGreen),
              ),
              IconButton(
                tooltip: 'Muat ulang riwayat',
                visualDensity: VisualDensity.compact,
                onPressed: _loadHistory,
                icon: const Icon(Icons.refresh_rounded,
                    size: 18, color: AppTheme.forestGreen),
              ),
            ],
          ),
          const Divider(height: 22),
          if (_riwayatAbsensi.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Belum ada catatan presensi yang tersimpan.',
                style: AppTheme.body(size: 13.5, color: AppTheme.inkMuted),
              ),
            )
          else
            ..._riwayatAbsensi.take(10).map((row) {
              final jenis = row['jenis']?.toString() ?? '-';
              final metode = row['metode']?.toString() ?? 'GPS';
              final waktu = row['waktu_absen']?.toString() ?? '-';
              final statusKehadiran =
                  row['status_kehadiran']?.toString() ?? 'Hadir';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    StatusPill(label: jenis),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$statusKehadiran • Metode $metode',
                            style: AppTheme.cardTitle(
                              size: 13.5,
                              color: AppTheme.inkPrimary,
                            ),
                          ),
                          Text(
                            waktu,
                            style: AppTheme.caption(
                              size: 12,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _QrScanFeedback {
  final bool isSuccess;
  final String title;
  final String statusBadge;
  final String message;
  final IconData icon;
  final Color accentColor;
  final Color bgColor;

  const _QrScanFeedback({
    required this.isSuccess,
    required this.title,
    required this.statusBadge,
    required this.message,
    required this.icon,
    required this.accentColor,
    required this.bgColor,
  });
}
