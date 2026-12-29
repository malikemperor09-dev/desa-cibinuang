import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/admin_galeri_tab.dart';
import '../widgets/admin_pemerintahan_tab.dart';
import '../widgets/admin_qr_absensi_tab.dart';
import '../widgets/admin_umkm_sistem_tabs.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/desa_image.dart';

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
      _showSnack('Username dan Password wajib diisi.', AppTheme.statusWarning);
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
      _showSnack(e.toString(), AppTheme.statusDanger);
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
        _showSnack(
            'Sesi berakhir. Silakan login kembali.', AppTheme.statusWarning);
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

  Future<bool> _confirmDelete(String label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Konfirmasi Hapus Data',
          style: AppTheme.heading(size: 18, color: AppTheme.inkPrimary),
        ),
        content: Text(
          'Yakin ingin menghapus $label? Tindakan ini tidak dapat dibatalkan.',
          style: AppTheme.body(size: 14, color: AppTheme.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: AppTheme.primaryButtonStyle(
              backgroundColor: AppTheme.statusDanger,
              foregroundColor: AppTheme.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Permanen'),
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
          title: Text(
            'Perbarui Status ${item['kode_surat'] ?? ''}',
            style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.cream,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Text(
                      '${item['jenis_surat'] ?? '-'}\nPemohon: ${item['nama_lengkap'] ?? '-'}',
                      style: AppTheme.body(
                          size: 13, color: AppTheme.inkPrimary),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    dropdownColor: AppTheme.white,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Status Permohonan Surat',
                    ),
                    items: _statusSuratOptions
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setStateDialog(() => selectedStatus = val);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: catatanController,
                    maxLines: 3,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Catatan Admin untuk Pemohon',
                      hint: 'Contoh: Surat siap diambil di loket pelayanan',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      err!,
                      style: AppTheme.body(
                          size: 12.5, color: AppTheme.statusDanger),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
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
                            content: Text(
                                'Status pengajuan surat berhasil diperbarui.'),
                            backgroundColor: AppTheme.statusSuccess,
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
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppTheme.white),
                    )
                  : const Text('Simpan Perubahan'),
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
    String selectedStatus = _statusPengaduanOptions.contains(currentStatus)
        ? currentStatus
        : 'Diproses';
    final tanggapanController =
        TextEditingController(text: item['tanggapan_admin']?.toString() ?? '');
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            'Tindak Lanjut ${item['kode_laporan'] ?? ''}',
            style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.cream,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Text(
                      'Kategori: ${item['kategori'] ?? '-'}\n${item['pesan'] ?? ''}',
                      style: AppTheme.body(
                          size: 13, color: AppTheme.inkPrimary),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    dropdownColor: AppTheme.white,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Status Penanganan',
                    ),
                    items: _statusPengaduanOptions
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setStateDialog(() => selectedStatus = val);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: tanggapanController,
                    maxLines: 3,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Tanggapan Resmi Pemerintah Desa',
                      hint: 'Tuliskan tindak lanjut penanganan...',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      err!,
                      style: AppTheme.body(
                          size: 12.5, color: AppTheme.statusDanger),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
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
                            content:
                                Text('Status pengaduan berhasil diperbarui.'),
                            backgroundColor: AppTheme.statusSuccess,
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
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppTheme.white),
                    )
                  : const Text('Simpan Tanggapan'),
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
    final picker = ImagePicker();
    final judulController =
        TextEditingController(text: existing?['judul']?.toString() ?? '');
    final tanggalController =
        TextEditingController(text: existing?['tanggal']?.toString() ?? '');
    final snippetController =
        TextEditingController(text: existing?['snippet']?.toString() ?? '');
    final isiController =
        TextEditingController(text: existing?['isi_lengkap']?.toString() ?? '');
    String? selectedGambarUrl = existing?['gambar_url']?.toString();
    XFile? pickedFoto;
    Uint8List? pickedBytes;
    bool removeFoto = false;
    bool isPublished = existing == null ? true : existing['is_published'] != 0;
    bool saving = false;
    String? err;
    final galleryChoices = GalleryPhotoCache.instance.photos;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final previewUrl = removeFoto
              ? ''
              : ApiService.resolveImageUrl(selectedGambarUrl);
          return AlertDialog(
            title: Text(
              isEdit ? 'Edit Berita Desa' : 'Tulis Berita Desa Baru',
              style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Foto Utama Berita (Upload atau Pilih dari Galeri Desa)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.cream,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Foto Dokumentasi Berita (Opsional)',
                            style: AppTheme.label(
                                size: 12.5, color: AppTheme.inkPrimary),
                          ),
                          const SizedBox(height: 8),
                          if (pickedBytes != null)
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusSm),
                              child: SizedBox(
                                height: 148,
                                width: double.infinity,
                                child: Image.memory(
                                  pickedBytes!,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                          else if (previewUrl.isNotEmpty)
                            SizedBox(
                              height: 148,
                              width: double.infinity,
                              child: DesaImage(
                                imageUrl: previewUrl,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusSm),
                                cacheWidth: 640,
                              ),
                            ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                style: AppTheme.secondaryOutlineStyle(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 11, vertical: 8),
                                ),
                                onPressed: () async {
                                  final file = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    maxWidth: 1440,
                                    maxHeight: 1440,
                                    imageQuality: 84,
                                  );
                                  if (file != null) {
                                    final bytes = await file.readAsBytes();
                                    setStateDialog(() {
                                      pickedFoto = file;
                                      pickedBytes = bytes;
                                      removeFoto = false;
                                    });
                                  }
                                },
                                icon: const Icon(Icons.upload_file_outlined,
                                    size: 15),
                                label: const Text('Unggah Foto'),
                              ),
                              if (galleryChoices.isNotEmpty)
                                PopupMenuButton<String>(
                                  tooltip: 'Pilih dari Galeri Foto Desa',
                                  onSelected: (url) {
                                    setStateDialog(() {
                                      selectedGambarUrl = url;
                                      pickedFoto = null;
                                      pickedBytes = null;
                                      removeFoto = false;
                                    });
                                  },
                                  itemBuilder: (_) => galleryChoices
                                      .take(12)
                                      .map(
                                        (g) => PopupMenuItem<String>(
                                          value: g['foto_url']?.toString() ?? '',
                                          child: Text(
                                            '${g['judul'] ?? 'Foto'} (${g['kategori'] ?? '-'})',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 11, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.white,
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusSm),
                                      border: Border.all(
                                          color: AppTheme.forestGreen),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.photo_library_outlined,
                                          size: 15,
                                          color: AppTheme.forestGreen,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Pilih dari Galeri Desa',
                                          style: AppTheme.label(
                                            size: 12.5,
                                            color: AppTheme.forestGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (pickedBytes != null || previewUrl.isNotEmpty)
                                TextButton(
                                  onPressed: () {
                                    setStateDialog(() {
                                      pickedFoto = null;
                                      pickedBytes = null;
                                      selectedGambarUrl = null;
                                      removeFoto = true;
                                    });
                                  },
                                  child: const Text(
                                    'Hapus Foto',
                                    style: TextStyle(
                                        color: AppTheme.statusDanger),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: judulController,
                      style:
                          AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Judul Berita *',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tanggalController,
                      style:
                          AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Tanggal Publikasi (opsional)',
                        hint: 'Contoh: 28 Desember 2026',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: snippetController,
                      maxLines: 2,
                      style:
                          AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Ringkasan Singkat (opsional)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: isiController,
                      maxLines: 5,
                      style:
                          AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Isi Lengkap Berita *',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppTheme.forestGreen,
                      title: Text(
                        'Tampilkan ke Publik (Terbitkan)',
                        style: AppTheme.body(
                          size: 13.5,
                          color: AppTheme.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      value: isPublished,
                      onChanged: (val) =>
                          setStateDialog(() => isPublished = val),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        err!,
                        style: AppTheme.body(
                            size: 12.5, color: AppTheme.statusDanger),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: AppTheme.primaryButtonStyle(),
                onPressed: saving
                    ? null
                    : () async {
                        if (judulController.text.trim().isEmpty ||
                            isiController.text.trim().isEmpty) {
                          setStateDialog(
                              () => err = 'Judul dan isi berita wajib diisi.');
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
                              gambarUrl: selectedGambarUrl,
                              foto: pickedFoto,
                              removeFoto: removeFoto,
                              isPublished: isPublished,
                            );
                          } else {
                            await ApiService.createBerita(
                              judul: judulController.text,
                              isiLengkap: isiController.text,
                              tanggal: tanggalController.text,
                              snippet: snippetController.text,
                              gambarUrl: selectedGambarUrl,
                              foto: pickedFoto,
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
                              backgroundColor: AppTheme.statusSuccess,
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
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppTheme.white),
                      )
                    : Text(isEdit ? 'Simpan Perubahan' : 'Terbitkan Berita'),
              ),
            ],
          );
        },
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
    final judulController =
        TextEditingController(text: existing?['judul']?.toString() ?? '');
    final waktuController =
        TextEditingController(text: existing?['waktu_label']?.toString() ?? '');
    final lokasiController =
        TextEditingController(text: existing?['lokasi']?.toString() ?? '');
    final deskripsiController =
        TextEditingController(text: existing?['deskripsi']?.toString() ?? '');
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            isEdit ? 'Edit Agenda Kegiatan' : 'Tambah Agenda Desa Baru',
            style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: judulController,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Judul Agenda Kegiatan *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: waktuController,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Hari, Tanggal & Jam *',
                      hint: 'Contoh: Minggu, 28 Des 2026 • 08.00 WIB',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: lokasiController,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Lokasi Kegiatan (opsional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: deskripsiController,
                    maxLines: 3,
                    style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                    decoration: AppTheme.inputDecoration(
                      label: 'Keterangan Kegiatan (opsional)',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      err!,
                      style: AppTheme.body(
                          size: 12.5, color: AppTheme.statusDanger),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
              onPressed: saving
                  ? null
                  : () async {
                      if (judulController.text.trim().isEmpty ||
                          waktuController.text.trim().isEmpty) {
                        setStateDialog(() =>
                            err = 'Judul dan waktu agenda wajib diisi.');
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
                            backgroundColor: AppTheme.statusSuccess,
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
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppTheme.white),
                    )
                  : Text(isEdit ? 'Simpan Perubahan' : 'Simpan Agenda'),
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

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRouteKey: 'admin',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeaderBanner(
            category: 'Ruang Kerja Tata Kelola Pemerintahan',
            title: 'Dashboard Administrator Desa',
            subtitle:
                'Kelola verifikasi pengajuan surat warga, tindak lanjut laporan masyarakat, publikasi berita, agenda desa, serta pemantauan presensi perangkat.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: ContentContainer(
              child: _isLoggedIn
                  ? _buildDashboardWorkspace(context)
                  : _buildLoginCard(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard() {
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
                  padding: const EdgeInsets.all(28),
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
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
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
                          'Portal Pengelola Desa',
                          style: AppTheme.eyebrow(
                            size: 11.5,
                            color: AppTheme.warmSandDark,
                          ),
                        ),
                        Text(
                          'Login Admin & Perangkat',
                          style: AppTheme.heading(
                              size: 19, color: AppTheme.inkPrimary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _usernameController,
                style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                decoration: AppTheme.inputDecoration(
                  label: 'Username / NIPD',
                  prefixIcon: Icons.person_outline_rounded,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                onSubmitted: (_) => _login(),
                style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                decoration: AppTheme.inputDecoration(
                  label: 'Kata Sandi',
                  prefixIcon: Icons.lock_outline_rounded,
                ),
              ),
              const SizedBox(height: 24),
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
                              strokeWidth: 2, color: AppTheme.white),
                        )
                      : const Icon(Icons.lock_open_rounded, size: 18),
                  label: const Text('Masuk Dashboard'),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.sageGreen,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.sageBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 18,
                      color: AppTheme.forestGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Akses terbatas untuk Administrator dan Perangkat Pemerintah Desa Cibinuang yang terdaftar.',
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

  Widget _buildDashboardWorkspace(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 960;

    final user = ApiService.currentUser;
    final fullName = user?['full_name']?.toString() ?? '-';
    final jabatan = user?['jabatan']?.toString() ?? '-';
    final role = (user?['role']?.toString() ?? 'perangkat').toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Top Session Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.forestGreen,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: AppTheme.warmSand,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              fullName,
                              style: AppTheme.heading(
                                  size: 16, color: AppTheme.inkPrimary),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: ApiService.isAdmin
                                    ? AppTheme.warmSandLight
                                    : AppTheme.sageGreen,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusSm),
                              ),
                              child: Text(
                                role,
                                style: AppTheme.label(
                                  size: 10.5,
                                  color: ApiService.isAdmin
                                      ? AppTheme.warmSandDark
                                      : AppTheme.forestGreen,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          jabatan,
                          style: AppTheme.body(
                              size: 12.8, color: AppTheme.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                    onPressed: _loadAllData,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Segarkan'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      borderColor: AppTheme.statusDanger,
                      foregroundColor: AppTheme.statusDanger,
                    ),
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text('Keluar'),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 2. KPI Metrics Strip
        _buildSummaryMetricsStrip(),

        const SizedBox(height: 26),

        // 3. Workspace Layout: Sidebar Rail di Desktop, Horizontal Tab Bar di Mobile/Tablet
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 245,
                child: _buildDesktopSideNav(),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: _buildMainContentArea(),
              ),
            ],
          )
        else ...[
          _buildMobileTabSelector(),
          const SizedBox(height: 18),
          _buildMainContentArea(),
        ],
      ],
    );
  }

  Widget _buildSummaryMetricsStrip() {
    final metrics = [
      ('Total Surat', '${_summary['total_surat'] ?? 0}', Icons.mail_outline_rounded),
      ('Dalam Proses', '${_summary['surat_proses'] ?? 0}', Icons.hourglass_top_rounded),
      ('Surat Siap', '${_summary['surat_siap'] ?? 0}', Icons.task_alt_rounded),
      ('Pengaduan', '${_summary['total_pengaduan'] ?? 0}', Icons.campaign_outlined),
      ('Berita Desa', '${_summary['total_berita'] ?? 0}', Icons.newspaper_outlined),
      ('Agenda', '${_summary['total_agenda'] ?? 0}', Icons.event_outlined),
      ('Log Presensi', '${_summary['total_absensi'] ?? 0}', Icons.fingerprint_rounded),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.forestGreen,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final cols = w >= 980 ? 7 : (w >= 620 ? 4 : 2);
          final itemW = (w - ((cols - 1) * 14)) / cols;

          return Wrap(
            spacing: 14,
            runSpacing: 14,
            children: metrics.map((m) {
              return SizedBox(
                width: itemW,
                child: Row(
                  children: [
                    Icon(m.$3, size: 20, color: AppTheme.warmSand),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.$2,
                            style: AppTheme.heading(
                              size: 19,
                              color: AppTheme.white,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            m.$1,
                            style: AppTheme.body(
                              size: 11.5,
                              color: AppTheme.sageGreen.withValues(alpha: 0.85),
                              height: 1.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  List<(String, String, int, IconData)> get _tabsMeta => [
        ('surat', 'Permohonan Surat', _suratList.length, Icons.description_outlined),
        ('pengaduan', 'Pengaduan Warga', _pengaduanList.length, Icons.forum_outlined),
        ('pemerintahan', 'Struktur Pemerintahan', (_summary['total_pemerintahan'] as num?)?.toInt() ?? 0, Icons.account_balance_outlined),
        ('qr_absensi', 'Manajemen QR Perangkat', (_summary['total_qr_perangkat'] as num?)?.toInt() ?? _absensiList.length, Icons.qr_code_scanner_rounded),
        ('galeri', 'Manajemen Foto / Galeri', (_summary['total_galeri'] as num?)?.toInt() ?? 0, Icons.photo_library_outlined),
        ('umkm', 'Katalog UMKM Desa', (_summary['total_umkm'] as num?)?.toInt() ?? 0, Icons.storefront_outlined),
        ('berita', 'Publikasi Berita', _beritaList.length, Icons.newspaper_outlined),
        ('agenda', 'Agenda Kegiatan', _agendaList.length, Icons.event_note_outlined),
        ('absensi', 'Log Foto Presensi', _absensiList.length, Icons.badge_outlined),
        ('sistem', 'Profil, Lembaga & Backup', (_summary['total_lembaga'] as num?)?.toInt() ?? 0, Icons.settings_suggest_outlined),
      ];

  Widget _buildDesktopSideNav() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            child: Text(
              'Modul Pengelolaan',
              style: AppTheme.eyebrow(
                size: 11.5,
                color: AppTheme.inkMuted,
              ),
            ),
          ),
          ..._tabsMeta.map((tab) {
            final active = _activeTab == tab.$1;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: active ? AppTheme.sageGreen : Colors.transparent,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  onTap: () => setState(() => _activeTab = tab.$1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 11),
                    child: Row(
                      children: [
                        Icon(
                          tab.$4,
                          size: 18,
                          color: active
                              ? AppTheme.forestGreen
                              : AppTheme.inkSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tab.$2,
                            style: AppTheme.body(
                              size: 13.5,
                              color: active
                                  ? AppTheme.forestGreen
                                  : AppTheme.inkPrimary,
                              weight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: active
                                ? AppTheme.forestGreen
                                : AppTheme.cream,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSm),
                          ),
                          child: Text(
                            '${tab.$3}',
                            style: AppTheme.label(
                              size: 11,
                              color: active
                                  ? AppTheme.white
                                  : AppTheme.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMobileTabSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _tabsMeta.map((tab) {
        final active = _activeTab == tab.$1;
        return InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          onTap: () => setState(() => _activeTab = tab.$1),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: active ? AppTheme.forestGreen : AppTheme.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(
                color: active ? AppTheme.forestGreen : AppTheme.borderSubtle,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  tab.$4,
                  size: 16,
                  color: active ? AppTheme.warmSand : AppTheme.forestGreen,
                ),
                const SizedBox(width: 7),
                Text(
                  '${tab.$2} (${tab.$3})',
                  style: AppTheme.label(
                    size: 12,
                    color: active ? AppTheme.white : AppTheme.inkPrimary,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMainContentArea() {
    if (_isLoading) {
      return const LoadingStatePanel(
          label: 'Memuat data pengelolaan administrasi...');
    }
    if (_errorMessage != null) {
      return ApiErrorPanel(message: _errorMessage!, onRetry: _loadAllData);
    }

    switch (_activeTab) {
      case 'pengaduan':
        return _buildPengaduanTab();
      case 'pemerintahan':
        return AdminPemerintahanTab(onDataChanged: _loadAllData);
      case 'qr_absensi':
        return AdminQrAbsensiTab(onDataChanged: _loadAllData);
      case 'galeri':
        return AdminGaleriTab(onDataChanged: _loadAllData);
      case 'umkm':
        return AdminUmkmTab(onDataChanged: _loadAllData);
      case 'berita':
        return _buildBeritaTab();
      case 'agenda':
        return _buildAgendaTab();
      case 'absensi':
        return _buildAbsensiTab();
      case 'sistem':
        return AdminProfilSistemTab(onDataChanged: _loadAllData);
      default:
        return _buildSuratTab();
    }
  }

  // ==================== TAB 1: SURAT ====================
  Widget _buildSuratTab() {
    return _buildWorkspacePanel(
      title: 'Daftar Permohonan Surat Warga',
      subtitle: 'Verifikasi kelengkapan NIK dan perbarui status dokumen warga.',
      body: _suratList.isEmpty
          ? const EmptyStatePanel(
              icon: Icons.description_outlined,
              title: 'Belum Ada Pengajuan Surat',
              subtitle: 'Tidak ada antrean surat administrasi warga saat ini.',
            )
          : Column(
              children: [
                for (int i = 0; i < _suratList.length; i++) ...[
                  if (i > 0) const Divider(height: 28),
                  _buildSuratAdminRow(_suratList[i]),
                ],
              ],
            ),
    );
  }

  Widget _buildSuratAdminRow(Map<String, dynamic> s) {
    final status = s['status']?.toString() ?? 'Proses';
    final catatan = s['catatan_admin']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.sageGreen,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    ),
                    child: Text(
                      s['kode_surat']?.toString() ?? '-',
                      style: AppTheme.label(
                          size: 11, color: AppTheme.forestGreen),
                    ),
                  ),
                  Text(
                    s['jenis_surat']?.toString() ?? '-',
                    style: AppTheme.heading(
                        size: 16, color: AppTheme.inkPrimary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(label: status),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 20,
          runSpacing: 6,
          children: [
            _metaPair('Pemohon', s['nama_lengkap']?.toString() ?? '-'),
            _metaPair('NIK', s['nik']?.toString() ?? '-'),
            _metaPair('WhatsApp', s['no_wa']?.toString() ?? '-'),
            _metaPair('PIN Lacak', s['pin_lacak']?.toString() ?? '-'),
            _metaPair('Tanggal', s['tanggal_label']?.toString() ?? '-'),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Keperluan: ${s['keperluan'] ?? '-'}',
          style: AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
        ),
        if (catatan.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.cream,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Text(
              'Catatan Admin: $catatan',
              style: AppTheme.body(
                size: 12.5,
                color: AppTheme.forestGreen,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              style: AppTheme.primaryButtonStyle(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              ),
              onPressed: () => _showUpdateSuratDialog(s),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Ubah Status'),
            ),
            if (ApiService.isAdmin)
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  borderColor: AppTheme.statusDanger,
                  foregroundColor: AppTheme.statusDanger,
                ),
                onPressed: () async {
                  final ok =
                      await _confirmDelete('surat ${s['kode_surat']}');
                  if (!ok) return;
                  try {
                    await ApiService.deleteSurat((s['id'] as num).toInt());
                    _showSnack(
                        'Pengajuan surat dihapus.', AppTheme.statusSuccess);
                    _loadAllData();
                  } catch (e) {
                    _showSnack(e.toString(), AppTheme.statusDanger);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 15),
                label: const Text('Hapus'),
              ),
          ],
        ),
      ],
    );
  }

  // ==================== TAB 2: PENGADUAN ====================
  Widget _buildPengaduanTab() {
    return _buildWorkspacePanel(
      title: 'Tindak Lanjut Pengaduan Masyarakat',
      subtitle: 'Berikan tanggapan resmi dan perbarui status penanganan laporan warga.',
      body: _pengaduanList.isEmpty
          ? const EmptyStatePanel(
              icon: Icons.forum_outlined,
              title: 'Belum Ada Pengaduan Warga',
              subtitle: 'Seluruh laporan aspirasi masyarakat akan masuk di modul ini.',
            )
          : Column(
              children: [
                for (int i = 0; i < _pengaduanList.length; i++) ...[
                  if (i > 0) const Divider(height: 28),
                  _buildPengaduanAdminRow(_pengaduanList[i]),
                ],
              ],
            ),
    );
  }

  Widget _buildPengaduanAdminRow(Map<String, dynamic> p) {
    final status = p['status']?.toString() ?? 'Diproses';
    final tanggapan = p['tanggapan_admin']?.toString() ?? '';
    final fotoUrl = ApiService.resolveImageUrl(p['foto_url']?.toString());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fotoUrl.isNotEmpty) ...[
              SizedBox(
                width: 72,
                height: 72,
                child: DesaImage(
                  imageUrl: fotoUrl,
                  title: 'Lampiran Pengaduan ${p['kode_laporan'] ?? ''}',
                  subtitle: p['kategori']?.toString(),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  enableLightboxOnTap: true,
                  cacheWidth: 320,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.warmSandLight,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Text(
                          p['kode_laporan']?.toString() ?? '-',
                          style: AppTheme.label(
                              size: 11, color: AppTheme.warmSandDark),
                        ),
                      ),
                      StatusPill(label: status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p['kategori']?.toString() ?? '-',
                    style: AppTheme.heading(
                        size: 15.5, color: AppTheme.inkPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p['pesan']?.toString() ?? '',
                    style: AppTheme.body(
                        size: 13.8, color: AppTheme.inkSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pelapor: ${p['nama_pelapor'] ?? 'Warga'} • PIN Lacak: ${p['pin_lacak'] ?? '-'} • ${p['tanggal_label'] ?? '-'}',
                    style: AppTheme.body(size: 12, color: AppTheme.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (tanggapan.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.sageGreen.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Text(
              'Tanggapan Desa: $tanggapan',
              style: AppTheme.body(
                size: 12.5,
                color: AppTheme.forestGreen,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              style: AppTheme.primaryButtonStyle(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              ),
              onPressed: () => _showUpdatePengaduanDialog(p),
              icon: const Icon(Icons.reply_rounded, size: 16),
              label: const Text('Tindak Lanjuti'),
            ),
            if (ApiService.isAdmin)
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  borderColor: AppTheme.statusDanger,
                  foregroundColor: AppTheme.statusDanger,
                ),
                onPressed: () async {
                  final ok = await _confirmDelete(
                      'pengaduan ${p['kode_laporan']}');
                  if (!ok) return;
                  try {
                    await ApiService.deletePengaduan((p['id'] as num).toInt());
                    _showSnack('Pengaduan dihapus.', AppTheme.statusSuccess);
                    _loadAllData();
                  } catch (e) {
                    _showSnack(e.toString(), AppTheme.statusDanger);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 15),
                label: const Text('Hapus'),
              ),
          ],
        ),
      ],
    );
  }

  // ==================== TAB 3: BERITA ====================
  Widget _buildBeritaTab() {
    return _buildWorkspacePanel(
      title: 'Manajemen Berita & Pengumuman Desa',
      subtitle: 'Tulis kabar kegiatan baru, sunting konten, atau atur status publikasi.',
      headerAction: ElevatedButton.icon(
        style: AppTheme.primaryButtonStyle(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        onPressed: () => _showBeritaFormDialog(),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Tulis Berita'),
      ),
      body: _beritaList.isEmpty
          ? const EmptyStatePanel(
              icon: Icons.newspaper_outlined,
              title: 'Belum Ada Berita',
              subtitle: 'Tambahkan berita pertama menggunakan tombol Tulis Berita.',
            )
          : Column(
              children: [
                for (int i = 0; i < _beritaList.length; i++) ...[
                  if (i > 0) const Divider(height: 26),
                  _buildBeritaAdminRow(_beritaList[i]),
                ],
              ],
            ),
    );
  }

  Widget _buildBeritaAdminRow(Map<String, dynamic> b) {
    final published = b['is_published'] != 0;
    final imgUrl = ApiService.resolveImageUrl(b['gambar_url']?.toString());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imgUrl.isNotEmpty) ...[
              SizedBox(
                width: 64,
                height: 64,
                child: DesaImage(
                  imageUrl: imgUrl,
                  title: b['judul']?.toString(),
                  subtitle: b['tanggal']?.toString(),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  enableLightboxOnTap: true,
                  cacheWidth: 260,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b['tanggal']?.toString() ?? '-',
                    style: AppTheme.label(
                        size: 11.5, color: AppTheme.warmSandDark),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    b['judul']?.toString() ?? '-',
                    style: AppTheme.heading(
                        size: 16.5, color: AppTheme.inkPrimary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            StatusPill(label: published ? 'Terbit' : 'Draft'),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          b['snippet']?.toString() ?? '',
          style: AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: AppTheme.secondaryOutlineStyle(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              onPressed: () => _showBeritaFormDialog(existing: b),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Sunting Berita'),
            ),
            if (ApiService.isAdmin)
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  borderColor: AppTheme.statusDanger,
                  foregroundColor: AppTheme.statusDanger,
                ),
                onPressed: () async {
                  final ok =
                      await _confirmDelete('berita "${b['judul']}"');
                  if (!ok) return;
                  try {
                    await ApiService.deleteBerita((b['id'] as num).toInt());
                    _showSnack('Berita dihapus.', AppTheme.statusSuccess);
                    _loadAllData();
                  } catch (e) {
                    _showSnack(e.toString(), AppTheme.statusDanger);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 15),
                label: const Text('Hapus'),
              ),
          ],
        ),
      ],
    );
  }

  // ==================== TAB 4: AGENDA ====================
  Widget _buildAgendaTab() {
    return _buildWorkspacePanel(
      title: 'Manajemen Agenda Kegiatan Desa',
      subtitle: 'Jadwalkan kegiatan warga dan musyawarah desa untuk ditampilkan di Portal Warga.',
      headerAction: ElevatedButton.icon(
        style: AppTheme.primaryButtonStyle(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        onPressed: () => _showAgendaFormDialog(),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Tambah Agenda'),
      ),
      body: _agendaList.isEmpty
          ? const EmptyStatePanel(
              icon: Icons.event_note_outlined,
              title: 'Belum Ada Agenda Desa',
              subtitle: 'Jadwal kegiatan desa yang ditambahkan akan tampil di sini.',
            )
          : Column(
              children: [
                for (int i = 0; i < _agendaList.length; i++) ...[
                  if (i > 0) const Divider(height: 26),
                  _buildAgendaAdminRow(_agendaList[i]),
                ],
              ],
            ),
    );
  }

  Widget _buildAgendaAdminRow(Map<String, dynamic> a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          a['judul']?.toString() ?? '-',
          style: AppTheme.heading(size: 16.5, color: AppTheme.inkPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          a['waktu_label']?.toString() ?? '-',
          style: AppTheme.body(
            size: 13,
            color: AppTheme.forestGreen,
            weight: FontWeight.w600,
          ),
        ),
        if ((a['lokasi']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            'Lokasi: ${a['lokasi']}',
            style: AppTheme.body(size: 12.8, color: AppTheme.inkMuted),
          ),
        ],
        if ((a['deskripsi']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            a['deskripsi']!.toString(),
            style: AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: AppTheme.secondaryOutlineStyle(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              onPressed: () => _showAgendaFormDialog(existing: a),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Sunting Agenda'),
            ),
            if (ApiService.isAdmin)
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  borderColor: AppTheme.statusDanger,
                  foregroundColor: AppTheme.statusDanger,
                ),
                onPressed: () async {
                  final ok =
                      await _confirmDelete('agenda "${a['judul']}"');
                  if (!ok) return;
                  try {
                    await ApiService.deleteAgenda((a['id'] as num).toInt());
                    _showSnack('Agenda dihapus.', AppTheme.statusSuccess);
                    _loadAllData();
                  } catch (e) {
                    _showSnack(e.toString(), AppTheme.statusDanger);
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 15),
                label: const Text('Hapus'),
              ),
          ],
        ),
      ],
    );
  }

  // ==================== TAB 5: ABSENSI ====================
  Widget _buildAbsensiTab() {
    return _buildWorkspacePanel(
      title: 'Rekapitulasi Presensi Perangkat Desa',
      subtitle: 'Catatan kehadiran GPS dan swafoto aparatur Pemerintah Desa Cibinuang.',
      body: _absensiList.isEmpty
          ? const EmptyStatePanel(
              icon: Icons.badge_outlined,
              title: 'Belum Ada Data Presensi',
              subtitle: 'Rekap kehadiran masuk dan pulang perangkat desa akan muncul di sini.',
            )
          : Column(
              children: [
                for (int i = 0; i < _absensiList.length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  _buildAbsensiAdminRow(_absensiList[i]),
                ],
              ],
            ),
    );
  }

  Widget _buildAbsensiAdminRow(Map<String, dynamic> row) {
    final jenis = row['jenis']?.toString() ?? '-';
    final fotoUrl = ApiService.resolveImageUrl(row['foto_url']?.toString());

    return Row(
      children: [
        if (fotoUrl.isNotEmpty) ...[
          SizedBox(
            width: 54,
            height: 54,
            child: DesaImage(
              imageUrl: fotoUrl,
              title: 'Swafoto Presensi ${row['full_name'] ?? ''}',
              subtitle: row['waktu_absen']?.toString(),
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              enableLightboxOnTap: true,
              cacheWidth: 260,
            ),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusPill(label: jenis),
                  Text(
                    row['full_name']?.toString() ?? '-',
                    style: AppTheme.heading(
                        size: 15, color: AppTheme.inkPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${row['jabatan'] ?? '-'} • ${row['waktu_absen'] ?? '-'}',
                style: AppTheme.body(size: 12.8, color: AppTheme.inkSecondary),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.sageGreen,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          child: Text(
            '${row['jarak_meter'] ?? 0} m',
            style: AppTheme.label(size: 12, color: AppTheme.forestGreen),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkspacePanel({
    required String title,
    required String subtitle,
    required Widget body,
    Widget? headerAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTheme.heading(
                        size: 19, color: AppTheme.forestGreen),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTheme.body(size: 13, color: AppTheme.inkMuted),
                  ),
                ],
              ),
              if (headerAction != null) headerAction,
            ],
          ),
          const Divider(height: 28),
          body,
        ],
      ),
    );
  }

  Widget _metaPair(String label, String val) {
    return RichText(
      text: TextSpan(
        style: AppTheme.body(size: 12.8, color: AppTheme.inkMuted),
        children: [
          TextSpan(text: '$label: '),
          TextSpan(
            text: val,
            style: AppTheme.body(
              size: 12.8,
              color: AppTheme.inkPrimary,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
