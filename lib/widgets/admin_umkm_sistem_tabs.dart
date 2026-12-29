import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'desa_image.dart';

/// Tab pengelolaan Katalog UMKM Desa Cibinuang (terhubung ke tabel `umkm` di database).
class AdminUmkmTab extends StatefulWidget {
  final VoidCallback? onDataChanged;
  const AdminUmkmTab({super.key, this.onDataChanged});

  @override
  State<AdminUmkmTab> createState() => _AdminUmkmTabState();
}

class _AdminUmkmTabState extends State<AdminUmkmTab> {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await ApiService.fetchUmkm(includeInactive: true);
      if (!mounted) return;
      setState(() {
        _items = rows;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _showFormDialog({Map<String, dynamic>? existing}) {
    final messenger = ScaffoldMessenger.of(context);
    final isEdit = existing != null;
    final namaCtrl = TextEditingController(text: existing?['nama']?.toString() ?? '');
    final kategoriCtrl =
        TextEditingController(text: existing?['kategori']?.toString() ?? '');
    final pelakuCtrl =
        TextEditingController(text: existing?['pelaku_usaha']?.toString() ?? '');
    final lokasiCtrl = TextEditingController(
        text: existing?['lokasi']?.toString() ?? 'Desa Cibinuang');
    final deskripsiCtrl =
        TextEditingController(text: existing?['deskripsi']?.toString() ?? '');
    final infoCtrl =
        TextEditingController(text: existing?['info_unggulan']?.toString() ?? '');
    final waCtrl =
        TextEditingController(text: existing?['kontak_wa']?.toString() ?? '');
    final fotoUrlCtrl =
        TextEditingController(text: existing?['foto_url']?.toString() ?? '');
    final urutanCtrl =
        TextEditingController(text: '${existing?['urutan'] ?? _items.length + 1}');
    bool aktif = existing == null ? true : existing['aktif'] != 0;
    XFile? pickedFoto;
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            isEdit ? 'Edit Produk UMKM Desa' : 'Tambah Produk UMKM Baru',
            style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: namaCtrl,
                    decoration: AppTheme.inputDecoration(label: 'Nama Produk / Usaha *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: kategoriCtrl,
                    decoration: AppTheme.inputDecoration(
                      label: 'Kategori Usaha *',
                      hint: 'Contoh: Olahan Pangan Tradisional',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pelakuCtrl,
                    decoration: AppTheme.inputDecoration(
                      label: 'Pelaku Usaha / Kelompok *',
                      hint: 'Contoh: KWT Fawase / Mitra BUMDes Masagi',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: lokasiCtrl,
                    decoration: AppTheme.inputDecoration(label: 'Lokasi Dusun / Blok'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: deskripsiCtrl,
                    maxLines: 3,
                    decoration: AppTheme.inputDecoration(label: 'Deskripsi Produk *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: infoCtrl,
                    decoration: AppTheme.inputDecoration(
                      label: 'Keterangan Unggulan',
                      hint: 'Contoh: Kemasan 250g • Produksi Harian',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: waCtrl,
                          decoration:
                              AppTheme.inputDecoration(label: 'Kontak Pemesanan'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: urutanCtrl,
                          keyboardType: TextInputType.number,
                          decoration: AppTheme.inputDecoration(label: 'Urutan'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: fotoUrlCtrl,
                    decoration: AppTheme.inputDecoration(
                      label: 'URL Foto Produk (atau Unggah Gambar)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(),
                    onPressed: () async {
                      final file = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 1000,
                        imageQuality: 85,
                      );
                      if (file != null) {
                        setStateDialog(() => pickedFoto = file);
                      }
                    },
                    icon: const Icon(Icons.upload_file_outlined, size: 17),
                    label: Text(
                      pickedFoto != null
                          ? 'File dipilih: ${pickedFoto!.name}'
                          : 'Unggah Foto Produk dari Perangkat',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppTheme.forestGreen,
                    title: Text(
                      'Tampilkan di Katalog Beranda Publik',
                      style: AppTheme.body(
                        size: 13.5,
                        color: AppTheme.inkPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    value: aktif,
                    onChanged: (v) => setStateDialog(() => aktif = v),
                  ),
                  if (err != null)
                    Text(
                      err!,
                      style:
                          AppTheme.body(size: 12.5, color: AppTheme.statusDanger),
                    ),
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
                      if (namaCtrl.text.trim().isEmpty ||
                          kategoriCtrl.text.trim().isEmpty ||
                          pelakuCtrl.text.trim().isEmpty ||
                          deskripsiCtrl.text.trim().isEmpty) {
                        setStateDialog(
                            () => err = 'Field bertanda * wajib dilengkapi.');
                        return;
                      }
                      setStateDialog(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        final urutan = int.tryParse(urutanCtrl.text.trim()) ?? 0;
                        if (isEdit) {
                          await ApiService.updateUmkm(
                            id: (existing['id'] as num).toInt(),
                            nama: namaCtrl.text,
                            kategori: kategoriCtrl.text,
                            pelakuUsaha: pelakuCtrl.text,
                            lokasi: lokasiCtrl.text,
                            deskripsi: deskripsiCtrl.text,
                            infoUnggulan: infoCtrl.text,
                            kontakWa: waCtrl.text,
                            fotoUrl: fotoUrlCtrl.text,
                            urutan: urutan,
                            aktif: aktif,
                            foto: pickedFoto,
                          );
                        } else {
                          await ApiService.createUmkm(
                            nama: namaCtrl.text,
                            kategori: kategoriCtrl.text,
                            pelakuUsaha: pelakuCtrl.text,
                            lokasi: lokasiCtrl.text,
                            deskripsi: deskripsiCtrl.text,
                            infoUnggulan: infoCtrl.text,
                            kontakWa: waCtrl.text,
                            fotoUrl: fotoUrlCtrl.text,
                            urutan: urutan,
                            aktif: aktif,
                            foto: pickedFoto,
                          );
                        }
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(isEdit
                                ? 'Produk UMKM diperbarui.'
                                : 'Produk UMKM ditambahkan ke database.'),
                            backgroundColor: AppTheme.statusSuccess,
                          ),
                        );
                        await _loadData();
                        widget.onDataChanged?.call();
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: Text(isEdit ? 'Simpan' : 'Tambahkan'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      namaCtrl.dispose();
      kategoriCtrl.dispose();
      pelakuCtrl.dispose();
      lokasiCtrl.dispose();
      deskripsiCtrl.dispose();
      infoCtrl.dispose();
      waCtrl.dispose();
      fotoUrlCtrl.dispose();
      urutanCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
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
                    'Manajemen Katalog UMKM Desa',
                    style:
                        AppTheme.heading(size: 19, color: AppTheme.forestGreen),
                  ),
                  Text(
                    'Kelola etalase produk usaha warga dan mitra BUMDes Masagi di beranda.',
                    style: AppTheme.body(size: 13, color: AppTheme.inkMuted),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: AppTheme.primaryButtonStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onPressed: () => _showFormDialog(),
                icon: const Icon(Icons.add_business_outlined, size: 17),
                label: const Text('Tambah UMKM'),
              ),
            ],
          ),
          const Divider(height: 28),
          if (_isLoading)
            const LoadingStatePanel(label: 'Memuat data UMKM...')
          else if (_error != null)
            ApiErrorPanel(message: _error!, onRetry: _loadData)
          else if (_items.isEmpty)
            const EmptyStatePanel(
              icon: Icons.storefront_outlined,
              title: 'Belum Ada UMKM Terdaftar',
              subtitle: 'Tambahkan produk unggulan warga Desa Cibinuang.',
            )
          else
            Column(
              children: [
                for (int i = 0; i < _items.length; i++) ...[
                  if (i > 0) const Divider(height: 24),
                  _buildRow(_items[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRow(Map<String, dynamic> item) {
    final aktif = item['aktif'] != 0;
    final imgUrl = ApiService.resolveImageUrl(item['foto_url']?.toString());
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          child: SizedBox(
            width: 68,
            height: 68,
            child: imgUrl.isNotEmpty
                ? DesaImage(
                    imageUrl: imgUrl,
                    title: item['nama']?.toString(),
                    subtitle: item['kategori']?.toString(),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    enableLightboxOnTap: true,
                    cacheWidth: 300,
                    fallbackIcon: Icons.storefront_outlined,
                  )
                : Container(
                    color: AppTheme.sageGreen,
                    child: const Icon(Icons.storefront_outlined,
                        color: AppTheme.forestGreen),
                  ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    item['nama']?.toString() ?? '-',
                    style: AppTheme.heading(
                        size: 15.5, color: AppTheme.inkPrimary),
                  ),
                  StatusPill(label: aktif ? 'Aktif' : 'Nonaktif'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${item['kategori'] ?? '-'} • ${item['pelaku_usaha'] ?? '-'}',
                style: AppTheme.caption(
                  size: 12.5,
                  color: AppTheme.warmSandDark,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item['deskripsi']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(size: 13, color: AppTheme.inkSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: AppTheme.secondaryOutlineStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _showFormDialog(existing: item),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Sunting'),
                  ),
                  if (ApiService.isAdmin)
                    OutlinedButton.icon(
                      style: AppTheme.secondaryOutlineStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        borderColor: AppTheme.statusDanger,
                        foregroundColor: AppTheme.statusDanger,
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Hapus Produk UMKM?'),
                            content: Text(
                                'Hapus "${item['nama']}" dari katalog UMKM?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Batal'),
                              ),
                              ElevatedButton(
                                style: AppTheme.primaryButtonStyle(
                                  backgroundColor: AppTheme.statusDanger,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Hapus'),
                              ),
                            ],
                          ),
                        );
                        if (ok != true) return;
                        try {
                          await ApiService.deleteUmkm(
                              (item['id'] as num).toInt());
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Produk UMKM dihapus.'),
                              backgroundColor: AppTheme.statusSuccess,
                            ),
                          );
                          await _loadData();
                          widget.onDataChanged?.call();
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(e.toString()),
                              backgroundColor: AppTheme.statusDanger,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 15),
                      label: const Text('Hapus'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tab Pengaturan Profil Desa, Lembaga Desa, Keamanan Akun & Backup Database SQLite (Admin Only).
class AdminProfilSistemTab extends StatefulWidget {
  final VoidCallback? onDataChanged;
  const AdminProfilSistemTab({super.key, this.onDataChanged});

  @override
  State<AdminProfilSistemTab> createState() => _AdminProfilSistemTabState();
}

class _AdminProfilSistemTabState extends State<AdminProfilSistemTab> {
  final _sejarahCtrl = TextEditingController();
  final _visiCtrl = TextEditingController();
  final _misiCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _teleponCtrl = TextEditingController();
  final _alamatCtrl = TextEditingController();

  List<Map<String, dynamic>> _lembagaList = [];
  List<Map<String, dynamic>> _backups = [];
  bool _isLoading = true;
  bool _isSavingProfil = false;
  bool _isCreatingBackup = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _sejarahCtrl.dispose();
    _visiCtrl.dispose();
    _misiCtrl.dispose();
    _emailCtrl.dispose();
    _teleponCtrl.dispose();
    _alamatCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profil = await ApiService.fetchProfil();
      final lembaga = await ApiService.fetchLembaga();
      List<Map<String, dynamic>> backups = [];
      if (ApiService.isAdmin) {
        final bRes = await ApiService.fetchBackups();
        backups = List<Map<String, dynamic>>.from(
          ((bRes['backups'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
      if (!mounted) return;
      _sejarahCtrl.text = profil['sejarah']?.toString() ?? '';
      _visiCtrl.text = profil['visi']?.toString() ?? '';
      _misiCtrl.text = profil['misi']?.toString() ?? '';
      _emailCtrl.text = profil['email']?.toString() ?? '';
      _teleponCtrl.text = profil['telepon']?.toString() ?? '';
      _alamatCtrl.text = profil['alamat']?.toString() ?? '';
      setState(() {
        _lembagaList = lembaga;
        _backups = backups;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _saveProfil() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSavingProfil = true);
    try {
      await ApiService.updateProfilDesa(
        sejarah: _sejarahCtrl.text,
        visi: _visiCtrl.text,
        misi: _misiCtrl.text,
        email: _emailCtrl.text,
        telepon: _teleponCtrl.text,
        alamat: _alamatCtrl.text,
      );
      if (!mounted) return;
      setState(() => _isSavingProfil = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Profil resmi Desa Cibinuang berhasil diperbarui.'),
          backgroundColor: AppTheme.statusSuccess,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingProfil = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppTheme.statusDanger,
        ),
      );
    }
  }

  void _showLembagaDialog({Map<String, dynamic>? existing}) {
    final messenger = ScaffoldMessenger.of(context);
    final isEdit = existing != null;
    final namaCtrl = TextEditingController(text: existing?['nama']?.toString() ?? '');
    final pimpinanCtrl =
        TextEditingController(text: existing?['pimpinan']?.toString() ?? '');
    final deskripsiCtrl =
        TextEditingController(text: existing?['deskripsi']?.toString() ?? '');
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            isEdit ? 'Edit Lembaga Desa' : 'Tambah Lembaga Desa',
            style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: namaCtrl,
                    decoration: AppTheme.inputDecoration(label: 'Nama Lembaga *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pimpinanCtrl,
                    decoration:
                        AppTheme.inputDecoration(label: 'Ketua / Pimpinan *'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: deskripsiCtrl,
                    maxLines: 3,
                    decoration:
                        AppTheme.inputDecoration(label: 'Deskripsi Lembaga *'),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(err!,
                        style: AppTheme.body(
                            size: 12.5, color: AppTheme.statusDanger)),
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
                      if (namaCtrl.text.trim().isEmpty ||
                          pimpinanCtrl.text.trim().isEmpty ||
                          deskripsiCtrl.text.trim().isEmpty) {
                        setStateDialog(() => err = 'Semua field wajib diisi.');
                        return;
                      }
                      setStateDialog(() => saving = true);
                      try {
                        if (isEdit) {
                          await ApiService.updateLembaga(
                            id: (existing['id'] as num).toInt(),
                            nama: namaCtrl.text,
                            pimpinan: pimpinanCtrl.text,
                            deskripsi: deskripsiCtrl.text,
                          );
                        } else {
                          await ApiService.createLembaga(
                            nama: namaCtrl.text,
                            pimpinan: pimpinanCtrl.text,
                            deskripsi: deskripsiCtrl.text,
                          );
                        }
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Data lembaga desa tersimpan.'),
                            backgroundColor: AppTheme.statusSuccess,
                          ),
                        );
                        await _loadAll();
                        widget.onDataChanged?.call();
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      namaCtrl.dispose();
      pimpinanCtrl.dispose();
      deskripsiCtrl.dispose();
    });
  }

  void _showChangePasswordDialog() {
    final messenger = ScaffoldMessenger.of(context);
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: Text(
            'Ubah Kata Sandi Akun',
            style: AppTheme.heading(size: 18, color: AppTheme.forestGreen),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: oldCtrl,
                  obscureText: true,
                  decoration: AppTheme.inputDecoration(label: 'Kata Sandi Lama'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: AppTheme.inputDecoration(
                    label: 'Kata Sandi Baru (Min. 8 Karakter)',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(err!,
                      style: AppTheme.body(
                          size: 12.5, color: AppTheme.statusDanger)),
                ],
              ],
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
                        await ApiService.changePassword(
                          oldPassword: oldCtrl.text,
                          newPassword: newCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Kata sandi akun berhasil diperbarui.'),
                            backgroundColor: AppTheme.statusSuccess,
                          ),
                        );
                      } catch (e) {
                        setStateDialog(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
              child: const Text('Perbarui Sandi'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      oldCtrl.dispose();
      newCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingStatePanel(label: 'Memuat konfigurasi desa & sistem...');
    }
    if (_error != null) {
      return ApiErrorPanel(message: _error!, onRetry: _loadAll);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Keamanan Akun & Backup Database
        Container(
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
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Keamanan Akun & Cadangan Database Produksi',
                        style: AppTheme.heading(
                            size: 18, color: AppTheme.forestGreen),
                      ),
                      Text(
                        'Buat snapshot database SQLite (VACUUM INTO) secara konsisten atau perbarui kata sandi.',
                        style:
                            AppTheme.body(size: 13, color: AppTheme.inkMuted),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        style: AppTheme.secondaryOutlineStyle(),
                        onPressed: _showChangePasswordDialog,
                        icon: const Icon(Icons.lock_reset_rounded, size: 17),
                        label: const Text('Ganti Kata Sandi'),
                      ),
                      if (ApiService.isAdmin)
                        ElevatedButton.icon(
                          style: AppTheme.primaryButtonStyle(),
                          onPressed: _isCreatingBackup
                              ? null
                              : () async {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  setState(() => _isCreatingBackup = true);
                                  try {
                                    final snap =
                                        await ApiService.createBackupSnapshot();
                                    if (!mounted) return;
                                    setState(() => _isCreatingBackup = false);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Backup dibuat: ${snap['filename']}'),
                                        backgroundColor: AppTheme.statusSuccess,
                                      ),
                                    );
                                    await _loadAll();
                                  } catch (e) {
                                    if (!mounted) return;
                                    setState(() => _isCreatingBackup = false);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(e.toString()),
                                        backgroundColor: AppTheme.statusDanger,
                                      ),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.backup_outlined, size: 17),
                          label: const Text('Buat Backup DB'),
                        ),
                    ],
                  ),
                ],
              ),
              if (ApiService.isAdmin && _backups.isNotEmpty) ...[
                const Divider(height: 24),
                ..._backups.take(5).map((b) {
                  final fname = b['filename']?.toString() ?? '';
                  final dlUrl = ApiService.resolveImageUrl(
                    '/api/admin/backups/$fname',
                    includeAuthToken: true,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.storage_rounded,
                            size: 16, color: AppTheme.forestGreen),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$fname (${b['size_kb'] ?? 0} KB)',
                            style: AppTheme.caption(
                                size: 12.5, color: AppTheme.inkPrimary),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => launchUrl(
                            Uri.parse(dlUrl),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.download_rounded, size: 15),
                          label: const Text('Unduh'),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),

        const SizedBox(height: 22),

        // 2. Pengelolaan Lembaga Desa
        Container(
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
                    'Lembaga Kemasyarakatan Desa',
                    style:
                        AppTheme.heading(size: 18, color: AppTheme.forestGreen),
                  ),
                  if (ApiService.isAdmin)
                    ElevatedButton.icon(
                      style: AppTheme.primaryButtonStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                      ),
                      onPressed: () => _showLembagaDialog(),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Tambah'),
                    ),
                ],
              ),
              const Divider(height: 24),
              ..._lembagaList.map((l) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l['nama']?.toString() ?? '-',
                              style: AppTheme.heading(
                                  size: 15, color: AppTheme.inkPrimary),
                            ),
                            Text(
                              'Pimpinan: ${l['pimpinan'] ?? '-'}',
                              style: AppTheme.caption(
                                  size: 12.5, color: AppTheme.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (ApiService.isAdmin) ...[
                        IconButton(
                          tooltip: 'Sunting Lembaga',
                          onPressed: () => _showLembagaDialog(existing: l),
                          icon: const Icon(Icons.edit_outlined,
                              size: 18, color: AppTheme.forestGreen),
                        ),
                        IconButton(
                          tooltip: 'Hapus Lembaga',
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await ApiService.deleteLembaga(
                                (l['id'] as num).toInt());
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Lembaga desa dihapus.'),
                                backgroundColor: AppTheme.statusSuccess,
                              ),
                            );
                            await _loadAll();
                          },
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 18, color: AppTheme.statusDanger),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ),
        ),

        if (ApiService.isAdmin) ...[
          const SizedBox(height: 22),
          // 3. Pengelolaan Profil Desa
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppTheme.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profil Resmi, Visi Misi & Kontak Balai Desa',
                  style:
                      AppTheme.heading(size: 18, color: AppTheme.forestGreen),
                ),
                const Divider(height: 24),
                TextField(
                  controller: _visiCtrl,
                  maxLines: 2,
                  decoration: AppTheme.inputDecoration(label: 'Visi Desa'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _misiCtrl,
                  maxLines: 4,
                  decoration: AppTheme.inputDecoration(
                      label: 'Misi Desa (Satu poin per baris)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sejarahCtrl,
                  maxLines: 4,
                  decoration: AppTheme.inputDecoration(label: 'Sejarah Desa'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _teleponCtrl,
                        decoration:
                            AppTheme.inputDecoration(label: 'Telepon Resmi'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _emailCtrl,
                        decoration:
                            AppTheme.inputDecoration(label: 'Email Resmi'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _alamatCtrl,
                  decoration:
                      AppTheme.inputDecoration(label: 'Alamat Balai Desa'),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(),
                  onPressed: _isSavingProfil ? null : _saveProfil,
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Simpan Profil Desa'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
