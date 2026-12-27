import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoggedIn = ApiService.isLoggedIn;
  bool _isLoggingIn = false;
  bool _isLoading = false;
  String? _errorMessage;

  String _activeTab = 'surat';

  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _suratList = [];
  List<Map<String, dynamic>> _pengaduanList = [];
  List<Map<String, dynamic>> _beritaList = [];
  List<Map<String, dynamic>> _agendaList = [];
  List<Map<String, dynamic>> _absensiList = [];

  static const List<String> _statusSuratOptions = [
    'Menunggu',
    'Proses',
    'Siap',
    'Selesai',
    'Ditolak',
  ];

  static const List<String> _statusPengaduanOptions = [
    'Menunggu',
    'Diproses',
    'Ditindaklanjuti',
    'Selesai',
    'Ditolak',
  ];

  @override
  void initState() {
    super.initState();
    if (_isLoggedIn) {
      _loadAllData();
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      _showSnack('Username dan Password wajib diisi.', Colors.orange);
      return;
    }

    setState(() => _isLoggingIn = true);
    try {
      await ApiService.login(username: username, password: password);
      if (!mounted) return;
      setState(() {
        _isLoggedIn = true;
        _isLoggingIn = false;
      });
      await _loadAllData();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoggingIn = false);
      _showSnack(e.toString(), Colors.red);
    }
  }

  void _logout() {
    ApiService.clearSession();
    setState(() {
      _isLoggedIn = false;
      _summary = {};
      _suratList = [];
      _pengaduanList = [];
      _beritaList = [];
      _agendaList = [];
      _absensiList = [];
      _usernameController.clear();
      _passwordController.clear();
      _errorMessage = null;
    });
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        ApiService.fetchDashboard(),
        ApiService.fetchSurat(),
        ApiService.fetchPengaduan(),
        ApiService.fetchBerita(includeUnpublished: true),
        ApiService.fetchAgenda(),
        ApiService.fetchAbsensiHistory(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as Map<String, dynamic>;
        _suratList = results[1] as List<Map<String, dynamic>>;
        _pengaduanList = results[2] as List<Map<String, dynamic>>;
        _beritaList = results[3] as List<Map<String, dynamic>>;
        _agendaList = results[4] as List<Map<String, dynamic>>;
        _absensiList = results[5] as List<Map<String, dynamic>>;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        _logout();
        _showSnack('Sesi berakhir. Silakan login kembali.', Colors.orange);
        return;
      }
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Siap':
      case 'Selesai':
        return Colors.green;
      case 'Ditindaklanjuti':
        return Colors.blue;
      case 'Ditolak':
        return Colors.red;
      case 'Proses':
      case 'Diproses':
        return Colors.orange;
      default:
        return Colors.blueGrey;
    }
  }

  Future<bool> _confirmDelete(String label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.redAccent),
        ),
        title: const Text('Konfirmasi Hapus', style: TextStyle(color: Colors.white)),
        content: Text(
          'Yakin ingin menghapus $label? Tindakan ini tidak dapat dibatalkan.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  // ==================== DIALOG SURAT ====================
  void _showUpdateSuratDialog(Map<String, dynamic> item) {
    final messenger = ScaffoldMessenger.of(context);
    final currentStatus = item['status']?.toString() ?? 'Proses';
    String selectedStatus =
        _statusSuratOptions.contains(currentStatus) ? currentStatus : 'Proses';
    final catatanController =
        TextEditingController(text: item['catatan_admin']?.toString() ?? '');
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.amber),
          ),
          title: Text(
            'Ubah Status ${item['kode_surat'] ?? ''}',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item['jenis_surat'] ?? '-'}\nPemohon: ${item['nama_lengkap'] ?? '-'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  const Text('Status:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration('Pilih Status'),
                    items: _statusSuratOptions
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setStateDialog(() => selectedStatus = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text('Catatan Admin:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: catatanController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Contoh: Surat siap diambil di loket pelayanan'),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      setStateDialog(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await ApiService.updateSuratStatus(
                          id: (item['id'] as num).toInt(),
                          status: selectedStatus,
                          catatanAdmin: catatanController.text,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Status pengajuan surat berhasil diperbarui.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        _loadAllData();
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Text('Simpan', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    ).whenComplete(catatanController.dispose);
  }

  // ==================== DIALOG PENGADUAN ====================
  void _showUpdatePengaduanDialog(Map<String, dynamic> item) {
    final messenger = ScaffoldMessenger.of(context);
    final currentStatus = item['status']?.toString() ?? 'Diproses';
    String selectedStatus =
        _statusPengaduanOptions.contains(currentStatus) ? currentStatus : 'Diproses';
    final tanggapanController =
        TextEditingController(text: item['tanggapan_admin']?.toString() ?? '');
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.amber),
          ),
          title: Text(
            'Tindaklanjut ${item['kode_laporan'] ?? ''}',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kategori: ${item['kategori'] ?? '-'}\n${item['pesan'] ?? ''}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  const Text('Status:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration('Pilih Status'),
                    items: _statusPengaduanOptions
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setStateDialog(() => selectedStatus = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text('Tanggapan Admin:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: tanggapanController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Tuliskan tindaklanjut atau tanggapan desa...'),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      setStateDialog(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await ApiService.updatePengaduanStatus(
                          id: (item['id'] as num).toInt(),
                          status: selectedStatus,
                          tanggapanAdmin: tanggapanController.text,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Status pengaduan berhasil diperbarui.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        _loadAllData();
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Text('Simpan', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    ).whenComplete(tanggapanController.dispose);
  }

  // ==================== DIALOG BERITA ====================
  void _showBeritaFormDialog({Map<String, dynamic>? existing}) {
    final messenger = ScaffoldMessenger.of(context);
    final isEdit = existing != null;
    final judulController = TextEditingController(text: existing?['judul']?.toString() ?? '');
    final tanggalController = TextEditingController(text: existing?['tanggal']?.toString() ?? '');
    final snippetController = TextEditingController(text: existing?['snippet']?.toString() ?? '');
    final isiController = TextEditingController(text: existing?['isi_lengkap']?.toString() ?? '');
    bool isPublished = existing == null ? true : existing['is_published'] != 0;
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.amber),
          ),
          title: Text(
            isEdit ? 'Edit Berita Desa' : 'Tambah Berita Baru',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: judulController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Judul Berita *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tanggalController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Tanggal (opsional, mis: 27 Desember 2026)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: snippetController,
                    maxLines: 2,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Ringkasan singkat (opsional)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: isiController,
                    maxLines: 5,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Isi Lengkap Berita *'),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: Colors.amber,
                    title: const Text(
                      'Publikasikan Berita',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    value: isPublished,
                    onChanged: (val) => setStateDialog(() => isPublished = val),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      if (judulController.text.trim().isEmpty ||
                          isiController.text.trim().isEmpty) {
                        setStateDialog(() => err = 'Judul dan isi berita wajib diisi.');
                        return;
                      }
                      setStateDialog(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        if (isEdit) {
                          await ApiService.updateBerita(
                            id: (existing['id'] as num).toInt(),
                            judul: judulController.text,
                            isiLengkap: isiController.text,
                            tanggal: tanggalController.text,
                            snippet: snippetController.text,
                            isPublished: isPublished,
                          );
                        } else {
                          await ApiService.createBerita(
                            judul: judulController.text,
                            isiLengkap: isiController.text,
                            tanggal: tanggalController.text,
                            snippet: snippetController.text,
                            isPublished: isPublished,
                          );
                        }
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              isEdit
                                  ? 'Berita berhasil diperbarui.'
                                  : 'Berita baru berhasil ditambahkan.',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                        _loadAllData();
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : Text(
                      isEdit ? 'Simpan Perubahan' : 'Terbitkan',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      judulController.dispose();
      tanggalController.dispose();
      snippetController.dispose();
      isiController.dispose();
    });
  }

  // ==================== DIALOG AGENDA ====================
  void _showAgendaFormDialog({Map<String, dynamic>? existing}) {
    final messenger = ScaffoldMessenger.of(context);
    final isEdit = existing != null;
    final judulController = TextEditingController(text: existing?['judul']?.toString() ?? '');
    final waktuController =
        TextEditingController(text: existing?['waktu_label']?.toString() ?? '');
    final lokasiController = TextEditingController(text: existing?['lokasi']?.toString() ?? '');
    final deskripsiController =
        TextEditingController(text: existing?['deskripsi']?.toString() ?? '');
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.amber),
          ),
          title: Text(
            isEdit ? 'Edit Agenda Desa' : 'Tambah Agenda Baru',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: judulController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Judul Agenda *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: waktuController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Waktu (mis: Minggu, 28 Des 2026 • 08.00 WIB) *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: lokasiController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Lokasi (opsional)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: deskripsiController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration('Deskripsi (opsional)'),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      if (judulController.text.trim().isEmpty ||
                          waktuController.text.trim().isEmpty) {
                        setStateDialog(() => err = 'Judul dan waktu agenda wajib diisi.');
                        return;
                      }
                      setStateDialog(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        if (isEdit) {
                          await ApiService.updateAgenda(
                            id: (existing['id'] as num).toInt(),
                            judul: judulController.text,
                            waktuLabel: waktuController.text,
                            lokasi: lokasiController.text,
                            deskripsi: deskripsiController.text,
                          );
                        } else {
                          await ApiService.createAgenda(
                            judul: judulController.text,
                            waktuLabel: waktuController.text,
                            lokasi: lokasiController.text,
                            deskripsi: deskripsiController.text,
                          );
                        }
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              isEdit
                                  ? 'Agenda berhasil diperbarui.'
                                  : 'Agenda baru berhasil ditambahkan.',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                        _loadAllData();
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : Text(
                      isEdit ? 'Simpan' : 'Tambahkan',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      judulController.dispose();
      waktuController.dispose();
      lokasiController.dispose();
      deskripsiController.dispose();
    });
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.08),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.amber),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: Column(
                    children: [
                      Text(
                        'DASHBOARD ADMIN DESA',
                        style: TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Kelola status surat, tindaklanjut pengaduan, berita, agenda & rekap absensi',
                        style: TextStyle(color: Colors.white70, fontSize: 12.5),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                _isLoggedIn ? _buildDashboardContent() : _buildLoginCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginCard() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.dashboard_customize, color: Colors.amber, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Login Admin / Perangkat Desa',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 28, color: Colors.white24),
              TextField(
                controller: _usernameController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Username / NIPD',
                  labelStyle: const TextStyle(color: Colors.white70),
                  prefixIcon: const Icon(Icons.person, color: Colors.amber),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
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
                onSubmitted: (_) => _login(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  labelStyle: const TextStyle(color: Colors.white70),
                  prefixIcon: const Icon(Icons.lock, color: Colors.amber),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.amber),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _isLoggingIn ? null : _login,
                  child: _isLoggingIn
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : const Text(
                          'MASUK DASHBOARD',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'Demo Admin (akses penuh): admin / admin123\nDemo Perangkat (ubah status & konten): perangkat / 123456',
                  style: TextStyle(fontSize: 11, color: Colors.amberAccent, height: 1.4),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardContent() {
    final user = ApiService.currentUser;
    final fullName = user?['full_name']?.toString() ?? '-';
    final jabatan = user?['jabatan']?.toString() ?? '-';
    final role = (user?['role']?.toString() ?? 'perangkat').toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // User Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: Colors.amber,
                child: Icon(Icons.admin_panel_settings, color: Colors.black),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            fullName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: ApiService.isAdmin ? Colors.amber : Colors.lightBlueAccent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            role,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(jabatan, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.amber),
                tooltip: 'Muat ulang',
                onPressed: _loadAllData,
              ),
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.redAccent),
                tooltip: 'Keluar',
                onPressed: _logout,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Ringkasan Statistik
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildStatChip('Total Surat', '${_summary['total_surat'] ?? 0}', Icons.mail),
            _buildStatChip('Surat Proses', '${_summary['surat_proses'] ?? 0}', Icons.hourglass_top),
            _buildStatChip('Surat Siap', '${_summary['surat_siap'] ?? 0}', Icons.check_circle),
            _buildStatChip('Pengaduan', '${_summary['total_pengaduan'] ?? 0}', Icons.report),
            _buildStatChip('Berita', '${_summary['total_berita'] ?? 0}', Icons.newspaper),
            _buildStatChip('Agenda', '${_summary['total_agenda'] ?? 0}', Icons.event),
            _buildStatChip('Absensi', '${_summary['total_absensi'] ?? 0}', Icons.fingerprint),
          ],
        ),
        const SizedBox(height: 22),

        // Tab Navigation Pills
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildTabButton('surat', 'Surat (${_suratList.length})', Icons.assignment),
            _buildTabButton('pengaduan', 'Pengaduan (${_pengaduanList.length})', Icons.report_problem),
            _buildTabButton('berita', 'Berita (${_beritaList.length})', Icons.newspaper),
            _buildTabButton('agenda', 'Agenda (${_agendaList.length})', Icons.event_note),
            _buildTabButton('absensi', 'Absensi (${_absensiList.length})', Icons.badge),
          ],
        ),
        const SizedBox(height: 18),

        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: CircularProgressIndicator(color: Colors.amber),
            ),
          )
        else if (_errorMessage != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber),
            ),
            child: Column(
              children: [
                Text(_errorMessage!, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: _loadAllData,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ),
          )
        else
          _buildActiveTabView(),
      ],
    );
  }

  Widget _buildStatChip(String label, String value, IconData icon) {
    return Container(
      width: 130,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.amber, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(String key, String label, IconData icon) {
    final active = _activeTab == key;
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: active ? Colors.amber : Colors.white.withValues(alpha: 0.12),
        foregroundColor: active ? Colors.black : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: active ? Colors.amber : Colors.white.withValues(alpha: 0.25)),
        ),
      ),
      onPressed: () => setState(() => _activeTab = key),
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildActiveTabView() {
    switch (_activeTab) {
      case 'pengaduan':
        return _buildPengaduanTab();
      case 'berita':
        return _buildBeritaTab();
      case 'agenda':
        return _buildAgendaTab();
      case 'absensi':
        return _buildAbsensiTab();
      default:
        return _buildSuratTab();
    }
  }

  Widget _buildSuratTab() {
    if (_suratList.isEmpty) {
      return _emptyState('Belum ada pengajuan surat.');
    }
    return Column(
      children: _suratList.map((s) {
        final status = s['status']?.toString() ?? 'Proses';
        final catatan = s['catatan_admin']?.toString() ?? '';
        return _glassItemCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _badge(s['kode_surat']?.toString() ?? '-', Colors.amber, Colors.black),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s['jenis_surat']?.toString() ?? '-',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                  _badge(status, _statusColor(status), Colors.white),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Pemohon: ${s['nama_lengkap'] ?? '-'}  |  NIK: ${s['nik'] ?? '-'}\n'
                'WhatsApp: ${s['no_wa'] ?? '-'}  |  Tanggal: ${s['tanggal_label'] ?? '-'}\n'
                'Keperluan: ${s['keperluan'] ?? '-'}',
                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.45),
              ),
              if (catatan.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Catatan Admin: $catatan',
                  style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _showUpdateSuratDialog(s),
                    icon: const Icon(Icons.edit, size: 15),
                    label: const Text('Ubah Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  if (ApiService.isAdmin)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () async {
                        final ok = await _confirmDelete('surat ${s['kode_surat']}');
                        if (!ok) return;
                        try {
                          await ApiService.deleteSurat((s['id'] as num).toInt());
                          _showSnack('Pengajuan surat dihapus.', Colors.green);
                          _loadAllData();
                        } catch (e) {
                          _showSnack(e.toString(), Colors.red);
                        }
                      },
                      icon: const Icon(Icons.delete_outline, size: 15),
                      label: const Text('Hapus', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPengaduanTab() {
    if (_pengaduanList.isEmpty) {
      return _emptyState('Belum ada pengaduan warga.');
    }
    return Column(
      children: _pengaduanList.map((p) {
        final status = p['status']?.toString() ?? 'Diproses';
        final tanggapan = p['tanggapan_admin']?.toString() ?? '';
        final fotoUrl = ApiService.resolveImageUrl(p['foto_url']?.toString());
        return _glassItemCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (fotoUrl.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        fotoUrl,
                        width: 68,
                        height: 68,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _badge(p['kode_laporan']?.toString() ?? '-', Colors.amberAccent, Colors.black),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p['kategori']?.toString() ?? '-',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                              ),
                            ),
                            _badge(status, _statusColor(status), Colors.white),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(p['pesan']?.toString() ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 4),
                        Text(
                          'Pelapor: ${p['nama_pelapor'] ?? '-'} • ${p['tanggal_label'] ?? '-'}',
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                        if (tanggapan.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Tanggapan Desa: $tanggapan',
                            style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _showUpdatePengaduanDialog(p),
                    icon: const Icon(Icons.reply, size: 15),
                    label: const Text('Tindaklanjuti / Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  if (ApiService.isAdmin)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () async {
                        final ok = await _confirmDelete('pengaduan ${p['kode_laporan']}');
                        if (!ok) return;
                        try {
                          await ApiService.deletePengaduan((p['id'] as num).toInt());
                          _showSnack('Pengaduan dihapus.', Colors.green);
                          _loadAllData();
                        } catch (e) {
                          _showSnack(e.toString(), Colors.red);
                        }
                      },
                      icon: const Icon(Icons.delete_outline, size: 15),
                      label: const Text('Hapus', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildBeritaTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
            ),
            onPressed: () => _showBeritaFormDialog(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Tambah Berita', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 12),
        if (_beritaList.isEmpty)
          _emptyState('Belum ada berita.')
        else
          ..._beritaList.map((b) {
            final published = b['is_published'] != 0;
            return _glassItemCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          b['judul']?.toString() ?? '-',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _badge(
                        published ? 'Terbit' : 'Draft',
                        published ? Colors.green : Colors.blueGrey,
                        Colors.white,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(b['tanggal']?.toString() ?? '-', style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5)),
                  const SizedBox(height: 6),
                  Text(
                    b['snippet']?.toString() ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        onPressed: () => _showBeritaFormDialog(existing: b),
                        icon: const Icon(Icons.edit, size: 15),
                        label: const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                      if (ApiService.isAdmin)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: () async {
                            final ok = await _confirmDelete('berita "${b['judul']}"');
                            if (!ok) return;
                            try {
                              await ApiService.deleteBerita((b['id'] as num).toInt());
                              _showSnack('Berita dihapus.', Colors.green);
                              _loadAllData();
                            } catch (e) {
                              _showSnack(e.toString(), Colors.red);
                            }
                          },
                          icon: const Icon(Icons.delete_outline, size: 15),
                          label: const Text('Hapus', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildAgendaTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
            ),
            onPressed: () => _showAgendaFormDialog(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Tambah Agenda', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 12),
        if (_agendaList.isEmpty)
          _emptyState('Belum ada agenda desa.')
        else
          ..._agendaList.map((a) {
            return _glassItemCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a['judul']?.toString() ?? '-',
                    style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 14.5),
                  ),
                  const SizedBox(height: 4),
                  Text(a['waktu_label']?.toString() ?? '-', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if ((a['lokasi']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text('Lokasi: ${a['lokasi']}', style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
                  ],
                  if ((a['deskripsi']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(a['deskripsi']!.toString(), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        onPressed: () => _showAgendaFormDialog(existing: a),
                        icon: const Icon(Icons.edit, size: 15),
                        label: const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                      if (ApiService.isAdmin)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: () async {
                            final ok = await _confirmDelete('agenda "${a['judul']}"');
                            if (!ok) return;
                            try {
                              await ApiService.deleteAgenda((a['id'] as num).toInt());
                              _showSnack('Agenda dihapus.', Colors.green);
                              _loadAllData();
                            } catch (e) {
                              _showSnack(e.toString(), Colors.red);
                            }
                          },
                          icon: const Icon(Icons.delete_outline, size: 15),
                          label: const Text('Hapus', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildAbsensiTab() {
    if (_absensiList.isEmpty) {
      return _emptyState('Belum ada data absensi perangkat desa.');
    }
    return Column(
      children: _absensiList.map((row) {
        final jenis = row['jenis']?.toString() ?? '-';
        final isMasuk = jenis == 'MASUK';
        final fotoUrl = ApiService.resolveImageUrl(row['foto_url']?.toString());
        return _glassItemCard(
          child: Row(
            children: [
              if (fotoUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    fotoUrl,
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _badge(jenis, isMasuk ? Colors.green : Colors.orange, Colors.white),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            row['full_name']?.toString() ?? '-',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${row['jabatan'] ?? '-'} • ${row['waktu_absen'] ?? '-'}',
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Text(
                '${row['jarak_meter'] ?? 0} m',
                style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _glassItemCard({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: child,
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _emptyState(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Text(
        message,
        style: const TextStyle(color: Colors.white70, fontSize: 13),
        textAlign: TextAlign.center,
      ),
    );
  }
}
