import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'desa_image.dart';

/// Modul AdminFull: Pengelolaan Struktur Pemerintahan Desa secara lengkap.
/// Mendukung Desktop DataTable, Mobile Responsive Cards, pencarian, filter jabatan/tingkatan,
/// unggah foto dengan preview, atur urutan tampil, toggle aktif/nonaktif, dan konfirmasi hapus.
class AdminPemerintahanTab extends StatefulWidget {
  final VoidCallback? onDataChanged;

  const AdminPemerintahanTab({super.key, this.onDataChanged});

  @override
  State<AdminPemerintahanTab> createState() => _AdminPemerintahanTabState();
}

class _AdminPemerintahanTabState extends State<AdminPemerintahanTab> {
  final TextEditingController _searchController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  List<Map<String, dynamic>> _allOfficials = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';
  String _levelFilter = 'semua';

  @override
  void initState() {
    super.initState();
    _loadOfficials();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOfficials() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final rows = await ApiService.fetchPemerintahan(includeInactive: true);
      if (!mounted) return;
      setState(() {
        _allOfficials = rows;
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

  String _levelLabel(String? level) {
    switch (level) {
      case 'top':
        return 'Pimpinan (Kepala Desa)';
      case 'mid':
        return 'Sekretariat (Sekdes)';
      default:
        return 'Pelaksana (Kasi / Kaur / Kadus)';
    }
  }

  List<Map<String, dynamic>> get _filteredOfficials {
    final q = _searchQuery.trim().toLowerCase();
    return _allOfficials.where((item) {
      if (_levelFilter != 'semua' && item['level']?.toString() != _levelFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final nama = (item['nama']?.toString() ?? '').toLowerCase();
        final jabatan = (item['jabatan']?.toString() ?? '').toLowerCase();
        final deskripsi = (item['deskripsi']?.toString() ?? '').toLowerCase();
        return nama.contains(q) || jabatan.contains(q) || deskripsi.contains(q);
      }
      return true;
    }).toList();
  }

  void _showSnack(String msg, Color bg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: bg),
    );
  }

  Future<void> _toggleAktif(Map<String, dynamic> item) async {
    if (!ApiService.isAdmin) {
      _showSnack(
          'Hanya Administrator Desa yang dapat mengubah struktur pemerintahan.',
          AppTheme.statusWarning);
      return;
    }
    final id = (item['id'] as num).toInt();
    final currentlyActive = item['aktif'] != 0;
    try {
      await ApiService.updatePemerintahan(id: id, aktif: !currentlyActive);
      _showSnack(
        !currentlyActive
            ? '${item['nama']} diaktifkan pada halaman publik.'
            : '${item['nama']} dinonaktifkan dari halaman publik.',
        AppTheme.statusSuccess,
      );
      await _loadOfficials();
      widget.onDataChanged?.call();
    } catch (e) {
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
  }

  Future<void> _confirmAndDelete(Map<String, dynamic> item) async {
    if (!ApiService.isAdmin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Konfirmasi Hapus Perangkat Desa',
          style: AppTheme.cardTitle(size: 18, color: AppTheme.inkPrimary),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${item['nama']}" (${item['jabatan']})? Data yang dihapus tidak akan tampil lagi di halaman Pemerintahan Desa.',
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
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ApiService.deletePemerintahan((item['id'] as num).toInt());
      _showSnack('Data perangkat desa berhasil dihapus.', AppTheme.statusSuccess);
      await _loadOfficials();
      widget.onDataChanged?.call();
    } catch (e) {
      _showSnack(e.toString(), AppTheme.statusDanger);
    }
  }

  void _showFormDialog({Map<String, dynamic>? existing}) {
    if (!ApiService.isAdmin) {
      _showSnack(
          'Hanya akun Administrator yang dapat menambah atau menyunting struktur pemerintahan.',
          AppTheme.statusWarning);
      return;
    }

    final isEdit = existing != null;
    final namaCtrl =
        TextEditingController(text: existing?['nama']?.toString() ?? '');
    final jabatanCtrl =
        TextEditingController(text: existing?['jabatan']?.toString() ?? '');
    final deskripsiCtrl =
        TextEditingController(text: existing?['deskripsi']?.toString() ?? '');
    final kontakCtrl =
        TextEditingController(text: existing?['kontak']?.toString() ?? '');
    final urutanCtrl = TextEditingController(
      text: existing != null
          ? '${existing['urutan'] ?? 1}'
          : '${_allOfficials.length + 1}',
    );

    String selectedLevel = existing?['level']?.toString() ?? 'sub';
    if (!['top', 'mid', 'sub'].contains(selectedLevel)) {
      selectedLevel = 'sub';
    }
    bool isAktif = existing == null ? true : existing['aktif'] != 0;
    XFile? pickedFoto;
    Uint8List? pickedBytes;
    bool removeExistingFoto = false;
    final existingFotoUrl =
        ApiService.resolveImageUrl(existing?['foto_url']?.toString());

    bool saving = false;
    String? formErr;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
          return AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            title: Text(
              isEdit ? 'Sunting Perangkat Desa' : 'Tambah Perangkat Desa',
              style: AppTheme.cardTitle(size: 19, color: AppTheme.forestGreen),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: bottomInset > 0 ? 12 : 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Foto Preview & Upload Controls
                    Row(
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppTheme.sageGreen,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMd),
                            border: Border.all(color: AppTheme.sageBorder),
                          ),
                          child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMd),
                            child: pickedBytes != null
                                ? Image.memory(pickedBytes!, fit: BoxFit.cover)
                                : (!removeExistingFoto &&
                                        existingFotoUrl.isNotEmpty)
                                    ? Image.network(
                                        existingFotoUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                          Icons.person_outline_rounded,
                                          size: 32,
                                          color: AppTheme.forestGreen,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.person_outline_rounded,
                                        size: 32,
                                        color: AppTheme.forestGreen,
                                      ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Foto Profil Aparatur',
                                style: AppTheme.label(
                                  size: 12.5,
                                  color: AppTheme.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  OutlinedButton.icon(
                                    style: AppTheme.secondaryOutlineStyle(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 11, vertical: 8),
                                    ),
                                    onPressed: () async {
                                      final file = await _picker.pickImage(
                                        source: ImageSource.gallery,
                                        maxWidth: 720,
                                        maxHeight: 720,
                                        imageQuality: 85,
                                      );
                                      if (file != null) {
                                        final bytes = await file.readAsBytes();
                                        setStateDialog(() {
                                          pickedFoto = file;
                                          pickedBytes = bytes;
                                          removeExistingFoto = false;
                                        });
                                      }
                                    },
                                    icon: const Icon(
                                        Icons.photo_library_outlined,
                                        size: 15),
                                    label: const Text('Pilih Foto'),
                                  ),
                                  if (pickedBytes != null ||
                                      (!removeExistingFoto &&
                                          existingFotoUrl.isNotEmpty))
                                    TextButton(
                                      onPressed: () {
                                        setStateDialog(() {
                                          pickedFoto = null;
                                          pickedBytes = null;
                                          removeExistingFoto = true;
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
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: namaCtrl,
                      style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Nama Lengkap & Gelar *',
                        hint: 'Contoh: Drs. H. Mulyadi',
                        prefixIcon: Icons.badge_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: jabatanCtrl,
                      style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Jabatan Resmi *',
                        hint: 'Contoh: Kepala Seksi Pemerintahan',
                        prefixIcon: Icons.work_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedLevel,
                            isExpanded: true,
                            dropdownColor: AppTheme.white,
                            style: AppTheme.body(
                                size: 13.5, color: AppTheme.inkPrimary),
                            decoration: AppTheme.inputDecoration(
                              label: 'Tingkatan SOTK',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'top',
                                child: Text('Kepala Desa (Top)'),
                              ),
                              DropdownMenuItem(
                                value: 'mid',
                                child: Text('Sekretaris Desa (Mid)'),
                              ),
                              DropdownMenuItem(
                                value: 'sub',
                                child: Text('Pelaksana Kasi/Kaur'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setStateDialog(() => selectedLevel = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: urutanCtrl,
                            keyboardType: TextInputType.number,
                            style: AppTheme.body(
                                size: 14, color: AppTheme.inkPrimary),
                            decoration: AppTheme.inputDecoration(
                              label: 'Urutan Tampil',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: kontakCtrl,
                      style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Kontak Kedinasan (Opsional)',
                        hint: 'Email atau telepon kantor',
                        prefixIcon: Icons.phone_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: deskripsiCtrl,
                      maxLines: 3,
                      style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                      decoration: AppTheme.inputDecoration(
                        label: 'Tugas Pokok / Deskripsi Singkat (Opsional)',
                        hint: 'Uraian singkat bidang pelayanan perangkat...',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppTheme.forestGreen,
                      title: Text(
                        'Status Aktif (Tampilkan di Halaman Publik)',
                        style: AppTheme.body(
                          size: 13.5,
                          color: AppTheme.inkPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      value: isAktif,
                      onChanged: (v) => setStateDialog(() => isAktif = v),
                    ),
                    if (formErr != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        formErr!,
                        style: AppTheme.body(
                          size: 12.5,
                          color: AppTheme.statusDanger,
                        ),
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
                        if (namaCtrl.text.trim().isEmpty ||
                            jabatanCtrl.text.trim().isEmpty) {
                          setStateDialog(() {
                            formErr = 'Nama lengkap dan jabatan wajib diisi.';
                          });
                          return;
                        }
                        final parsedUrutan =
                            int.tryParse(urutanCtrl.text.trim()) ?? 0;
                        setStateDialog(() {
                          saving = true;
                          formErr = null;
                        });
                        try {
                          if (isEdit) {
                            await ApiService.updatePemerintahan(
                              id: (existing['id'] as num).toInt(),
                              nama: namaCtrl.text,
                              jabatan: jabatanCtrl.text,
                              level: selectedLevel,
                              urutan: parsedUrutan,
                              deskripsi: deskripsiCtrl.text,
                              kontak: kontakCtrl.text,
                              aktif: isAktif,
                              foto: pickedFoto,
                              removeFoto: removeExistingFoto,
                            );
                          } else {
                            await ApiService.createPemerintahan(
                              nama: namaCtrl.text,
                              jabatan: jabatanCtrl.text,
                              level: selectedLevel,
                              urutan: parsedUrutan,
                              deskripsi: deskripsiCtrl.text,
                              kontak: kontakCtrl.text,
                              aktif: isAktif,
                              foto: pickedFoto,
                            );
                          }
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          _showSnack(
                            isEdit
                                ? 'Data perangkat desa berhasil diperbarui.'
                                : 'Perangkat desa baru berhasil ditambahkan.',
                            AppTheme.statusSuccess,
                          );
                          await _loadOfficials();
                          widget.onDataChanged?.call();
                        } catch (e) {
                          setStateDialog(() {
                            saving = false;
                            formErr = e.toString();
                          });
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.white,
                        ),
                      )
                    : Text(isEdit ? 'Simpan Perubahan' : 'Tambahkan Perangkat'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      namaCtrl.dispose();
      jabatanCtrl.dispose();
      deskripsiCtrl.dispose();
      kontakCtrl.dispose();
      urutanCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useTableLayout = width >= 880;
    final filtered = _filteredOfficials;

    return Container(
      padding: EdgeInsets.all(width < 600 ? 18 : 24),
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
                    'Struktur Pemerintahan & Perangkat Desa',
                    style:
                        AppTheme.cardTitle(size: 19, color: AppTheme.forestGreen),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Perubahan data, urutan, foto, dan status aktif langsung tersinkron ke halaman Pemerintahan Desa.',
                    style: AppTheme.caption(size: 13, color: AppTheme.inkMuted),
                  ),
                ],
              ),
              if (ApiService.isAdmin)
                ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                  onPressed: () => _showFormDialog(),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text('Tambah Perangkat'),
                ),
            ],
          ),
          const SizedBox(height: 18),

          // Filter & Search Bar
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: AppTheme.body(size: 13.5, color: AppTheme.inkPrimary),
                  decoration: AppTheme.inputDecoration(
                    label: 'Cari nama atau jabatan perangkat...',
                    prefixIcon: Icons.search_rounded,
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filterChip('semua', 'Semua Jabatan'),
                  _filterChip('top', 'Kepala Desa'),
                  _filterChip('mid', 'Sekretaris'),
                  _filterChip('sub', 'Kasi / Kaur'),
                ],
              ),
            ],
          ),

          const Divider(height: 28),

          if (_isLoading)
            const LoadingStatePanel(
                label: 'Memuat daftar struktur pemerintahan...')
          else if (_errorMessage != null)
            ApiErrorPanel(message: _errorMessage!, onRetry: _loadOfficials)
          else if (filtered.isEmpty)
            EmptyStatePanel(
              icon: Icons.account_balance_outlined,
              title: 'Tidak ada data perangkat desa',
              subtitle: _searchQuery.isNotEmpty || _levelFilter != 'semua'
                  ? 'Tidak ditemukan perangkat desa yang sesuai dengan filter pencarian.'
                  : 'Tambahkan data aparatur pertama menggunakan tombol Tambah Perangkat.',
            )
          else if (useTableLayout)
            _buildDesktopTable(filtered)
          else
            _buildMobileCardList(filtered),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _levelFilter == key;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () => setState(() => _levelFilter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: active ? AppTheme.forestGreen : AppTheme.cream,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          border: Border.all(
            color: active ? AppTheme.forestGreen : AppTheme.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: AppTheme.label(
            size: 12,
            color: active ? AppTheme.white : AppTheme.inkSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String? rawFotoUrl,
      {double size = 44, String? nama, String? jabatan}) {
    final url = ApiService.resolveImageUrl(rawFotoUrl);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.sageGreen,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: AppTheme.sageBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        child: url.isNotEmpty
            ? DesaImage(
                imageUrl: url,
                title: nama,
                subtitle: jabatan,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                enableLightboxOnTap: true,
                cacheWidth: 260,
                fallbackIcon: Icons.person_outline_rounded,
              )
            : const Icon(
                Icons.person_outline_rounded,
                size: 20,
                color: AppTheme.forestGreen,
              ),
      ),
    );
  }

  Widget _buildDesktopTable(List<Map<String, dynamic>> rows) {
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 780),
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(AppTheme.cream),
            dataRowMinHeight: 62,
            dataRowMaxHeight: 84,
            columnSpacing: 22,
            columns: [
              DataColumn(
                  label: Text('Urutan',
                      style: AppTheme.label(color: AppTheme.inkPrimary))),
              DataColumn(
                  label: Text('Perangkat Desa',
                      style: AppTheme.label(color: AppTheme.inkPrimary))),
              DataColumn(
                  label: Text('Jabatan & Tingkatan',
                      style: AppTheme.label(color: AppTheme.inkPrimary))),
              DataColumn(
                  label: Text('Status Tampil',
                      style: AppTheme.label(color: AppTheme.inkPrimary))),
              DataColumn(
                  label: Text('Aksi',
                      style: AppTheme.label(color: AppTheme.inkPrimary))),
            ],
            rows: rows.map((item) {
              final aktif = item['aktif'] != 0;
              final kontak = item['kontak']?.toString() ?? '';
              return DataRow(
                cells: [
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.sageGreen,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      ),
                      child: Text(
                        '#${item['urutan'] ?? 0}',
                        style: AppTheme.label(
                            size: 12, color: AppTheme.forestGreen),
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildAvatar(item['foto_url']?.toString(), size: 42),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 230),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['nama']?.toString() ?? '-',
                                style: AppTheme.cardTitle(
                                    size: 14.5, color: AppTheme.inkPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (kontak.isNotEmpty)
                                Text(
                                  kontak,
                                  style: AppTheme.caption(
                                      size: 11.8, color: AppTheme.inkMuted),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['jabatan']?.toString() ?? '-',
                            style: AppTheme.body(
                              size: 13.5,
                              color: AppTheme.inkPrimary,
                              weight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _levelLabel(item['level']?.toString()),
                            style: AppTheme.caption(
                                size: 11.8, color: AppTheme.inkMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    InkWell(
                      onTap: ApiService.isAdmin ? () => _toggleAktif(item) : null,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      child: StatusPill(label: aktif ? 'Aktif' : 'Draft'),
                    ),
                  ),
                  DataCell(
                    ApiService.isAdmin
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Sunting perangkat',
                                icon: const Icon(Icons.edit_outlined,
                                    size: 18, color: AppTheme.forestGreen),
                                onPressed: () =>
                                    _showFormDialog(existing: item),
                              ),
                              IconButton(
                                tooltip: aktif ? 'Nonaktifkan' : 'Aktifkan',
                                icon: Icon(
                                  aktif
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 18,
                                  color: AppTheme.warmSandDark,
                                ),
                                onPressed: () => _toggleAktif(item),
                              ),
                              IconButton(
                                tooltip: 'Hapus perangkat',
                                icon: const Icon(Icons.delete_outline_rounded,
                                    size: 18, color: AppTheme.statusDanger),
                                onPressed: () => _confirmAndDelete(item),
                              ),
                            ],
                          )
                        : Text(
                            'Hanya baca',
                            style: AppTheme.caption(size: 12),
                          ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileCardList(List<Map<String, dynamic>> rows) {
    return Column(
      children: rows.map((item) {
        final aktif = item['aktif'] != 0;
        final deskripsi = item['deskripsi']?.toString() ?? '';
        final kontak = item['kontak']?.toString() ?? '';
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.cream,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAvatar(item['foto_url']?.toString(), size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '#${item['urutan'] ?? 0}',
                              style: AppTheme.label(
                                  size: 11.5, color: AppTheme.warmSandDark),
                            ),
                            StatusPill(label: aktif ? 'Aktif' : 'Draft'),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item['nama']?.toString() ?? '-',
                          style: AppTheme.cardTitle(
                              size: 15.5, color: AppTheme.inkPrimary),
                        ),
                        Text(
                          item['jabatan']?.toString() ?? '-',
                          style: AppTheme.body(
                            size: 13.2,
                            color: AppTheme.forestGreen,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _levelLabel(item['level']?.toString()),
                          style: AppTheme.caption(
                              size: 12, color: AppTheme.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (deskripsi.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  deskripsi,
                  style:
                      AppTheme.body(size: 13, color: AppTheme.inkSecondary),
                ),
              ],
              if (kontak.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Kontak: $kontak',
                  style: AppTheme.caption(
                      size: 12, color: AppTheme.inkPrimary, weight: FontWeight.w500),
                ),
              ],
              if (ApiService.isAdmin) ...[
                const Divider(height: 20),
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
                    OutlinedButton.icon(
                      style: AppTheme.secondaryOutlineStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        borderColor: AppTheme.warmSandDark,
                        foregroundColor: AppTheme.warmSandDark,
                      ),
                      onPressed: () => _toggleAktif(item),
                      icon: Icon(
                        aktif
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 15,
                      ),
                      label: Text(aktif ? 'Nonaktifkan' : 'Aktifkan'),
                    ),
                    OutlinedButton.icon(
                      style: AppTheme.secondaryOutlineStyle(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        borderColor: AppTheme.statusDanger,
                        foregroundColor: AppTheme.statusDanger,
                      ),
                      onPressed: () => _confirmAndDelete(item),
                      icon: const Icon(Icons.delete_outline_rounded, size: 15),
                      label: const Text('Hapus'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}
