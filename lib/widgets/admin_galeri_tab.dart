import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'desa_image.dart';

/// Modul AdminFull: Manajemen Foto / Galeri Desa Cibinuang.
/// Mendukung unggah foto ke storage permanen, preview sebelum simpan, kategori dinamis,
/// penempatan halaman publik (Hero Beranda, Profil Desa, Sorotan Berita, Galeri Desa, dll.),
/// urutan tampil, status unggulan (featured), dan pratinjau penuh di dalam aplikasi.
class AdminGaleriTab extends StatefulWidget {
  final VoidCallback? onDataChanged;
  const AdminGaleriTab({super.key, this.onDataChanged});

  @override
  State<AdminGaleriTab> createState() => _AdminGaleriTabState();
}

class _AdminGaleriTabState extends State<AdminGaleriTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  List<Map<String, dynamic>> _photos = [];
  bool _isLoading = true;
  String? _error;
  String _selectedCategory = 'semua';

  static const List<String> defaultCategories = [
    'Kegiatan desa',
    'Pemerintahan desa',
    'Pelayanan masyarakat',
    'Infrastruktur',
    'Potensi desa',
    'UMKM',
    'Lingkungan desa',
    'Dokumentasi kegiatan',
  ];

  static const List<(String, String)> placementOptions = [
    ('galeri', 'Galeri & Dokumentasi Desa (Umum)'),
    ('hero', 'Hero Section Utama Beranda'),
    ('profil', 'Foto Utama Profil & Sejarah Desa'),
    ('berita_utama', 'Foto Default Sorotan Berita Desa'),
  ];

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPhotos() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await ApiService.fetchGaleri(includeInactive: true);
      if (!mounted) return;
      setState(() {
        _photos = rows;
        _isLoading = false;
      });
      await GalleryPhotoCache.instance.ensureLoaded(forceRefresh: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  List<String> get _allAvailableCategories {
    final set = <String>{...defaultCategories};
    for (final p in _photos) {
      final c = p['kategori']?.toString().trim() ?? '';
      if (c.isNotEmpty) set.add(c);
    }
    return set.toList();
  }

  List<Map<String, dynamic>> get _filteredPhotos {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _photos.where((p) {
      if (_selectedCategory != 'semua' &&
          p['kategori']?.toString() != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        final j = (p['judul']?.toString() ?? '').toLowerCase();
        final d = (p['deskripsi']?.toString() ?? '').toLowerCase();
        final k = (p['kategori']?.toString() ?? '').toLowerCase();
        return j.contains(q) || d.contains(q) || k.contains(q);
      }
      return true;
    }).toList();
  }

  String _placementLabel(String? key) {
    for (final opt in placementOptions) {
      if (opt.$1 == key) return opt.$2;
    }
    return 'Galeri Desa';
  }

  void _showPhotoFormDialog({Map<String, dynamic>? existing}) {
    final messenger = ScaffoldMessenger.of(context);
    final isEdit = existing != null;

    final judulCtrl =
        TextEditingController(text: existing?['judul']?.toString() ?? '');
    final deskripsiCtrl =
        TextEditingController(text: existing?['deskripsi']?.toString() ?? '');
    final customCatCtrl = TextEditingController();
    final fotoUrlCtrl =
        TextEditingController(text: existing?['foto_url']?.toString() ?? '');
    final urutanCtrl = TextEditingController(
        text: '${existing?['urutan'] ?? _photos.length + 1}');

    final categories = [..._allAvailableCategories, '+ Kategori Baru...'];
    String selectedCat =
        existing?['kategori']?.toString() ?? defaultCategories.first;
    if (!categories.contains(selectedCat)) {
      categories.insert(0, selectedCat);
    }
    bool useCustomCat = false;

    String selectedPlacement = existing?['penempatan']?.toString() ?? 'galeri';
    if (!placementOptions.any((e) => e.$1 == selectedPlacement)) {
      selectedPlacement = 'galeri';
    }

    bool isFeatured = existing?['is_featured'] == 1;
    bool isAktif = existing == null ? true : existing['aktif'] != 0;
    XFile? pickedFile;
    Uint8List? pickedBytes;
    bool saving = false;
    String? err;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final previewUrl =
              ApiService.resolveImageUrl(fotoUrlCtrl.text.trim());
          return AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
            title: Text(
              isEdit
                  ? 'Sunting / Ganti Foto Desa'
                  : 'Unggah Foto Baru ke Galeri Desa',
              style: AppTheme.cardTitle(size: 18.5, color: AppTheme.forestGreen),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Live Image Preview Box
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      child: Container(
                        height: 190,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppTheme.sageGreen,
                          border: Border.all(color: AppTheme.sageBorder),
                        ),
                        child: pickedBytes != null
                            ? Image.memory(pickedBytes!, fit: BoxFit.cover)
                            : previewUrl.isNotEmpty
                                ? DesaImage(
                                    imageUrl: previewUrl,
                                    fit: BoxFit.cover,
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        size: 40,
                                        color: AppTheme.forestGreen,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Pilih file foto untuk melihat pratinjau sebelum menyimpan',
                                        style: AppTheme.caption(
                                          size: 12,
                                          color: AppTheme.forestGreen,
                                        ),
                                      ),
                                    ],
                                  ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          style: AppTheme.primaryButtonStyle(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                          ),
                          onPressed: () async {
                            final f = await _picker.pickImage(
                              source: ImageSource.gallery,
                              maxWidth: 1600,
                              maxHeight: 1600,
                              imageQuality: 85,
                            );
                            if (f != null) {
                              final b = await f.readAsBytes();
                              setStateDialog(() {
                                pickedFile = f;
                                pickedBytes = b;
                              });
                            }
                          },
                          icon: const Icon(Icons.upload_file_rounded, size: 17),
                          label: Text(isEdit
                              ? 'Ganti File Foto dari Perangkat'
                              : 'Pilih Foto dari Perangkat'),
                        ),
                        if (pickedBytes != null)
                          TextButton(
                            onPressed: () {
                              setStateDialog(() {
                                pickedFile = null;
                                pickedBytes = null;
                              });
                            },
                            child: const Text('Batalkan Pilihan File'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: judulCtrl,
                      decoration: AppTheme.inputDecoration(
                        label: 'Judul Foto *',
                        hint: 'Contoh: Dokumentasi Musrenbangdes Cibinuang',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCat,
                      isExpanded: true,
                      dropdownColor: AppTheme.white,
                      decoration:
                          AppTheme.inputDecoration(label: 'Kategori Foto'),
                      items: categories
                          .map((c) =>
                              DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        setStateDialog(() {
                          selectedCat = val;
                          useCustomCat = val == '+ Kategori Baru...';
                        });
                      },
                    ),
                    if (useCustomCat) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: customCatCtrl,
                        decoration: AppTheme.inputDecoration(
                          label: 'Nama Kategori Baru *',
                          hint: 'Contoh: Budaya & Adat Desa',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPlacement,
                      isExpanded: true,
                      dropdownColor: AppTheme.white,
                      decoration: AppTheme.inputDecoration(
                        label: 'Penempatan Foto di Halaman Publik',
                      ),
                      items: placementOptions
                          .map((p) => DropdownMenuItem(
                              value: p.$1, child: Text(p.$2)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() => selectedPlacement = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: deskripsiCtrl,
                      maxLines: 2,
                      decoration: AppTheme.inputDecoration(
                        label: 'Deskripsi / Keterangan Foto',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: fotoUrlCtrl,
                            onChanged: (_) => setStateDialog(() {}),
                            decoration: AppTheme.inputDecoration(
                              label: 'Atau URL Gambar (Opsional)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: urutanCtrl,
                            keyboardType: TextInputType.number,
                            decoration: AppTheme.inputDecoration(
                              label: 'Urutan Tampil',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppTheme.forestGreen,
                      title: Text(
                        'Jadikan Foto Utama / Unggulan',
                        style: AppTheme.body(
                          size: 13.5,
                          color: AppTheme.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      value: isFeatured,
                      onChanged: (v) => setStateDialog(() => isFeatured = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppTheme.forestGreen,
                      title: Text(
                        'Tampilkan di Halaman Publik',
                        style: AppTheme.body(
                          size: 13.5,
                          color: AppTheme.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      value: isAktif,
                      onChanged: (v) => setStateDialog(() => isAktif = v),
                    ),
                    if (err != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          err!,
                          style: AppTheme.body(
                              size: 12.5, color: AppTheme.statusDanger),
                        ),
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
              ElevatedButton.icon(
                style: AppTheme.primaryButtonStyle(),
                onPressed: saving
                    ? null
                    : () async {
                        final finalCat = useCustomCat
                            ? customCatCtrl.text.trim()
                            : selectedCat;
                        if (judulCtrl.text.trim().isEmpty || finalCat.isEmpty) {
                          setStateDialog(() =>
                              err = 'Judul dan kategori foto wajib diisi.');
                          return;
                        }
                        if (pickedFile == null &&
                            fotoUrlCtrl.text.trim().isEmpty) {
                          setStateDialog(() =>
                              err = 'Silakan pilih file foto terlebih dahulu.');
                          return;
                        }
                        setStateDialog(() {
                          saving = true;
                          err = null;
                        });
                        try {
                          final urutan =
                              int.tryParse(urutanCtrl.text.trim()) ?? 0;
                          if (isEdit) {
                            await ApiService.updateGaleriFoto(
                              id: (existing['id'] as num).toInt(),
                              judul: judulCtrl.text,
                              kategori: finalCat,
                              deskripsi: deskripsiCtrl.text,
                              penempatan: selectedPlacement,
                              urutan: urutan,
                              isFeatured: isFeatured,
                              aktif: isAktif,
                              fotoUrl: fotoUrlCtrl.text,
                              foto: pickedFile,
                            );
                          } else {
                            await ApiService.createGaleriFoto(
                              judul: judulCtrl.text,
                              kategori: finalCat,
                              deskripsi: deskripsiCtrl.text,
                              penempatan: selectedPlacement,
                              urutan: urutan,
                              isFeatured: isFeatured,
                              aktif: isAktif,
                              fotoUrl: fotoUrlCtrl.text,
                              foto: pickedFile,
                            );
                          }
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(isEdit
                                  ? 'Foto berhasil diperbarui dan disinkronkan ke halaman publik.'
                                  : 'Foto baru berhasil diunggah ke Galeri Desa.'),
                              backgroundColor: AppTheme.statusSuccess,
                            ),
                          );
                          await _loadPhotos();
                          widget.onDataChanged?.call();
                        } catch (e) {
                          setStateDialog(() {
                            saving = false;
                            err = e.toString();
                          });
                        }
                      },
                icon: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppTheme.white),
                      )
                    : const Icon(Icons.cloud_upload_outlined, size: 17),
                label: Text(isEdit ? 'Simpan Perubahan' : 'Simpan & Terbitkan'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      judulCtrl.dispose();
      deskripsiCtrl.dispose();
      customCatCtrl.dispose();
      fotoUrlCtrl.dispose();
      urutanCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredPhotos;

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
                    'Manajemen Foto / Galeri Desa',
                    style:
                        AppTheme.heading(size: 19, color: AppTheme.forestGreen),
                  ),
                  Text(
                    'Unggah dan atur foto Hero Beranda, Profil Desa, Berita, dan Dokumentasi Galeri langsung dari storage permanen.',
                    style: AppTheme.body(size: 13, color: AppTheme.inkMuted),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: AppTheme.primaryButtonStyle(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                ),
                onPressed: () => _showPhotoFormDialog(),
                icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                label: const Text('Unggah Foto Baru'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Filter & Search
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: AppTheme.inputDecoration(
                    label: 'Cari judul atau deskripsi foto...',
                    prefixIcon: Icons.search_rounded,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 250),
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  dropdownColor: AppTheme.white,
                  decoration: AppTheme.inputDecoration(label: 'Filter Kategori'),
                  items: [
                    const DropdownMenuItem(
                        value: 'semua', child: Text('Semua Kategori')),
                    ..._allAvailableCategories.map(
                        (c) => DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedCategory = v);
                  },
                ),
              ),
            ],
          ),

          const Divider(height: 28),

          if (_isLoading)
            const LoadingStatePanel(label: 'Memuat galeri foto desa...')
          else if (_error != null)
            ApiErrorPanel(message: _error!, onRetry: _loadPhotos)
          else if (filtered.isEmpty)
            const EmptyStatePanel(
              icon: Icons.photo_library_outlined,
              title: 'Belum Ada Foto pada Kategori Ini',
              subtitle:
                  'Gunakan tombol Unggah Foto Baru untuk menambahkan dokumentasi Desa Cibinuang.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final maxW = constraints.maxWidth;
                final cols = maxW >= 860 ? 3 : (maxW >= 540 ? 2 : 1);
                final cardW = (maxW - ((cols - 1) * 16)) / cols;

                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: filtered.map((p) {
                    final featured = p['is_featured'] == 1;
                    final aktif = p['aktif'] != 0;
                    final judul = p['judul']?.toString() ?? '-';
                    final deskripsi = p['deskripsi']?.toString() ?? '';
                    final fotoUrl = p['foto_url']?.toString() ?? '';

                    return Container(
                      width: cardW,
                      decoration: BoxDecoration(
                        color: AppTheme.cream,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(
                          color: featured
                              ? AppTheme.warmSand
                              : AppTheme.borderSubtle,
                          width: featured ? 1.5 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                SizedBox(
                                  height: 165,
                                  width: double.infinity,
                                  child: DesaImage(
                                    imageUrl: fotoUrl,
                                    title: judul,
                                    subtitle: deskripsi,
                                    enableLightboxOnTap: true,
                                    cacheWidth: 700,
                                  ),
                                ),
                                Positioned(
                                  left: 10,
                                  top: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppTheme.deepForest
                                          .withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusSm),
                                    ),
                                    child: Text(
                                      p['kategori']?.toString() ?? 'Galeri',
                                      style: AppTheme.label(
                                        size: 10.5,
                                        color: AppTheme.warmSand,
                                      ),
                                    ),
                                  ),
                                ),
                                if (featured)
                                  Positioned(
                                    right: 10,
                                    top: 10,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.warmSand,
                                        borderRadius: BorderRadius.circular(
                                            AppTheme.radiusSm),
                                      ),
                                      child: Text(
                                        'Unggulan',
                                        style: AppTheme.label(
                                          size: 10.5,
                                          color: AppTheme.deepForest,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          judul,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.cardTitle(
                                              size: 15,
                                              color: AppTheme.inkPrimary),
                                        ),
                                      ),
                                      StatusPill(
                                          label: aktif ? 'Aktif' : 'Draft'),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Penempatan: ${_placementLabel(p['penempatan']?.toString())} • Urutan #${p['urutan'] ?? 0}',
                                    style: AppTheme.caption(
                                      size: 11.5,
                                      color: AppTheme.forestGreen,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  if (deskripsi.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      deskripsi,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.body(
                                          size: 12.8,
                                          color: AppTheme.inkSecondary),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      OutlinedButton.icon(
                                        style: AppTheme.secondaryOutlineStyle(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 7),
                                        ),
                                        onPressed: () =>
                                            _showPhotoFormDialog(existing: p),
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 14),
                                        label: const Text('Sunting / Ganti'),
                                      ),
                                      if (ApiService.isAdmin)
                                        OutlinedButton.icon(
                                          style:
                                              AppTheme.secondaryOutlineStyle(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 7),
                                            borderColor: AppTheme.statusDanger,
                                            foregroundColor:
                                                AppTheme.statusDanger,
                                          ),
                                          onPressed: () async {
                                            final messenger =
                                                ScaffoldMessenger.of(context);
                                            final ok = await showDialog<bool>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                title: const Text(
                                                    'Hapus Foto dari Galeri?'),
                                                content: Text(
                                                    'Hapus permanen foto "$judul"?'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, false),
                                                    child: const Text('Batal'),
                                                  ),
                                                  ElevatedButton(
                                                    style: AppTheme
                                                        .primaryButtonStyle(
                                                      backgroundColor: AppTheme
                                                          .statusDanger,
                                                    ),
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, true),
                                                    child: const Text('Hapus'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (ok != true) return;
                                            try {
                                              await ApiService.deleteGaleriFoto(
                                                  (p['id'] as num).toInt());
                                              messenger.showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                      'Foto berhasil dihapus.'),
                                                  backgroundColor:
                                                      AppTheme.statusSuccess,
                                                ),
                                              );
                                              await _loadPhotos();
                                              widget.onDataChanged?.call();
                                            } catch (e) {
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(e.toString()),
                                                  backgroundColor:
                                                      AppTheme.statusDanger,
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 14),
                                          label: const Text('Hapus'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}
