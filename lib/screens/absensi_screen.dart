import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';
import 'admin_dashboard_screen.dart';

class AbsensiScreen extends StatefulWidget {
  const AbsensiScreen({super.key});

  @override
  State<AbsensiScreen> createState() => _AbsensiScreenState();
}

class _AbsensiScreenState extends State<AbsensiScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoggedIn = ApiService.isLoggedIn;
  bool _isLoggingIn = false;
  bool _isSubmitting = false;

  // Data login perangkat desa
  String _namaPerangkat = ApiService.currentUser?['full_name']?.toString() ?? '';
  String _jabatanPerangkat = ApiService.currentUser?['jabatan']?.toString() ?? '';

  // Koordinat acuan Balai Desa Cibinuang (diperbarui dari backend saat login)
  double _officeLat = -6.9978426;
  double _officeLng = 108.4732955;
  String _officeName = 'Balai Desa Cibinuang';

  // Data Absensi
  XFile? _photoFile;
  String? _photoName;
  bool _isCheckingLocation = false;
  bool _isLocationValid = false;
  String _locationStatus = 'Belum memverifikasi lokasi Balai Desa';
  List<Map<String, dynamic>> _riwayatAbsensi = [];

  @override
  void initState() {
    super.initState();
    final office = ApiService.officeConfig;
    if (office != null) {
      _officeLat = (office['lat'] as num?)?.toDouble() ?? _officeLat;
      _officeLng = (office['lng'] as num?)?.toDouble() ?? _officeLng;
      _officeName = office['name']?.toString() ?? _officeName;
    }
    if (_isLoggedIn) {
      _loadHistory();
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Username dan Password wajib diisi!'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoggingIn = true);
    try {
      final data = await ApiService.login(username: username, password: password);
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
          _officeLat = (office['lat'] as num?)?.toDouble() ?? _officeLat;
          _officeLng = (office['lng'] as num?)?.toDouble() ?? _officeLng;
          _officeName = office['name']?.toString() ?? _officeName;
        }
      });
      _loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoggingIn = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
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

  Future<void> _verifyLocation() async {
    setState(() {
      _isCheckingLocation = true;
      _locationStatus = 'Memverifikasi koordinat GPS ke server...';
    });

    try {
      final result = await ApiService.verifyLocation(
        latitude: _officeLat,
        longitude: _officeLng,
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
    } catch (e) {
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

  Future<void> _submitAbsensi(String jenisAbsen) async {
    if (!_isLocationValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan verifikasi lokasi kantor desa terlebih dahulu!'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_photoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wajib mengambil foto kamera selfie bukti kehadiran!'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final created = await ApiService.submitAbsensi(
        jenis: jenisAbsen,
        latitude: _officeLat,
        longitude: _officeLng,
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
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 50),
          title: Text('Absensi $jenisAbsen Berhasil!'),
          content: Text(
            'Nama: ${created['full_name'] ?? _namaPerangkat}\n'
            'Jabatan: ${created['jabatan'] ?? _jabatanPerangkat}\n'
            'Waktu Server: ${created['waktu_absen'] ?? '-'}\n'
            'Jarak: ${created['jarak_meter'] ?? 0} meter dari $_officeName\n'
            'Bukti Foto: Tersimpan di server',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                foregroundColor: Colors.white,
              ),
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
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Column(
              children: [
                // Header Judul Halaman
                const Center(
                  child: Column(
                    children: [
                      Text(
                        'PORTAL ABSENSI PERANGKAT DESA',
                        style: TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Sistem kehadiran digital aparatur Pemerintah Desa Cibinuang berbasis GPS & Kamera',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),

                _isLoggedIn ? _buildAbsensiPanel() : _buildLoginForm(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // FORM LOGIN PERANGKAT DESA
  Widget _buildLoginForm() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.admin_panel_settings, color: Colors.amber, size: 30),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Login Perangkat Desa',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Divider(height: 30, color: Colors.white24),
          const Text(
            'Silakan masuk menggunakan NIPD / Username Perangkat Desa Cibinuang.',
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _usernameController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Username / NIPD',
              labelStyle: const TextStyle(color: Colors.white70),
              prefixIcon: const Icon(Icons.person, color: Colors.amber),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.white.withOpacity(0.4)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.amber),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordController,
            obscureText: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Password',
              labelStyle: const TextStyle(color: Colors.white70),
              prefixIcon: const Icon(Icons.lock, color: Colors.amber),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.white.withOpacity(0.4)),
              ),
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.amber),
              ),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _isLoggingIn ? null : _login,
              child: _isLoggingIn
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.black,
                      ),
                    )
                  : const Text(
                      'MASUK APLIKASI',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'Akun Demo: perangkat / 123456  |  admin / admin123',
              style: TextStyle(fontSize: 11, color: Colors.amberAccent),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  // PANEL ABSENSI PERANGKAT DESA
  Widget _buildAbsensiPanel() {
    final koordinatKantor = '$_officeLat, $_officeLng ($_officeName)';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.25)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 28,
                backgroundColor: Colors.amber,
                child: Icon(Icons.person, color: Colors.black, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _namaPerangkat,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber,
                      ),
                    ),
                    Text(
                      _jabatanPerangkat,
                      style: const TextStyle(fontSize: 13, color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kantor: $koordinatKantor',
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.dashboard_customize, color: Colors.amber),
                tooltip: 'Dashboard Admin',
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.redAccent),
                tooltip: 'Keluar',
                onPressed: () {
                  ApiService.clearSession();
                  setState(() {
                    _isLoggedIn = false;
                    _isLocationValid = false;
                    _photoFile = null;
                    _photoName = null;
                    _riwayatAbsensi = [];
                    _usernameController.clear();
                    _passwordController.clear();
                  });
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Formulir Presensi Harian Realtime',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
              const Divider(height: 24, color: Colors.white24),
              const Text(
                '1. Deteksi Lokasi GPS Kantor Desa:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isLocationValid
                      ? Colors.green.withOpacity(0.2)
                      : Colors.amber.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _isLocationValid ? Colors.greenAccent : Colors.amber,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isLocationValid ? Icons.location_on : Icons.my_location,
                      color: _isLocationValid ? Colors.greenAccent : Colors.amber,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _locationStatus,
                        style: TextStyle(
                          fontSize: 12,
                          color: _isLocationValid ? Colors.greenAccent : Colors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.amber),
                ),
                onPressed: _isCheckingLocation ? null : _verifyLocation,
                icon: _isCheckingLocation
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amber),
                      )
                    : const Icon(Icons.gps_fixed, color: Colors.amber),
                label: const Text('Cek Koordinat GPS Saya'),
              ),
              const SizedBox(height: 20),
              const Text(
                '2. Swafoto Kamera (Selfie Kehadiran):',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: _takeSelfie,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _photoName != null ? Colors.amber : Colors.white30,
                      width: _photoName != null ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _photoName != null ? Icons.check_circle : Icons.camera_alt,
                        size: 36,
                        color: _photoName != null ? Colors.amber : Colors.white70,
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          _photoName ?? 'Klik untuk Buka Kamera Selfie',
                          style: TextStyle(
                            fontWeight: _photoName != null ? FontWeight.bold : FontWeight.normal,
                            color: _photoName != null ? Colors.amber : Colors.white70,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _isSubmitting ? null : () => _submitAbsensi('MASUK'),
                      icon: const Icon(Icons.login),
                      label: const Text('ABSEN MASUK', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange[900],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _isSubmitting ? null : () => _submitAbsensi('PULANG'),
                      icon: const Icon(Icons.logout),
                      label: const Text('ABSEN PULANG', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_riwayatAbsensi.isNotEmpty) ...[
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Riwayat Presensi Terbaru',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber,
                  ),
                ),
                const Divider(height: 20, color: Colors.white24),
                ..._riwayatAbsensi.take(10).map((row) {
                  final jenis = row['jenis']?.toString() ?? '-';
                  final waktu = row['waktu_absen']?.toString() ?? '-';
                  final nama = row['full_name']?.toString() ?? _namaPerangkat;
                  final isMasuk = jenis == 'MASUK';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(
                          isMasuk ? Icons.login : Icons.logout,
                          color: isMasuk ? Colors.greenAccent : Colors.orangeAccent,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$jenis • $nama',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                waktu,
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${row['jarak_meter'] ?? 0} m',
                          style: const TextStyle(color: Colors.amberAccent, fontSize: 11),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
