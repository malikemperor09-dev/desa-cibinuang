import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/scroll_motion.dart';
import 'layanan_screen.dart';

/// Portal Warga Digital dengan prinsip Privacy-by-Design:
/// - TIDAK pernah menampilkan daftar pengaduan atau pengajuan surat milik warga lain.
/// - Menyediakan fitur Lacak Pengaduan / Permohonan Surat menggunakan Kode Referensi Unik + PIN Pelacakan
///   (atau 4 digit terakhir NIK / Nomor WhatsApp).
/// - Menampilkan Agenda Kegiatan Desa yang bersifat publik.
class PortalWargaScreen extends StatefulWidget {
  final String? initialKodeReferensi;
  final String? initialPin;

  const PortalWargaScreen({
    super.key,
    this.initialKodeReferensi,
    this.initialPin,
  });

  /// Menampilkan dialog bukti pengiriman privat berisi Kode Referensi + PIN Pelacakan 6 digit
  /// agar warga dapat mencatat atau menyalinnya.
  static Future<void> showReferenceReceiptDialog(
    BuildContext context, {
    required String title,
    required String kodeReferensi,
    required String pinLacak,
    VoidCallback? onTrackNow,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppTheme.statusSuccessBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                color: AppTheme.statusSuccess,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style:
                    AppTheme.cardTitle(size: 18, color: AppTheme.forestGreen),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Demi menjaga privasi data pribadi warga, laporan Anda bersifat rahasia dan tidak ditampilkan ke publik. Simpan Kode Referensi dan PIN berikut untuk melacak perkembangan:',
                  style: AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.sageGreen,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: AppTheme.sageBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kode Referensi',
                        style:
                            AppTheme.caption(size: 12, color: AppTheme.inkMuted),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        kodeReferensi,
                        style: AppTheme.heading(
                          size: 19,
                          color: AppTheme.forestGreen,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const Divider(height: 18),
                      Text(
                        'PIN Pelacakan Rahasia',
                        style:
                            AppTheme.caption(size: 12, color: AppTheme.inkMuted),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        pinLacak,
                        style: AppTheme.heading(
                          size: 20,
                          color: AppTheme.warmSandDark,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton.icon(
            style: AppTheme.secondaryOutlineStyle(),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: 'Kode Referensi: $kodeReferensi\nPIN Pelacakan: $pinLacak',
                ),
              );
              if (!ctx.mounted) return;
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(
                  content: Text('Kode referensi & PIN berhasil disalin.'),
                  backgroundColor: AppTheme.forestGreen,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Salin Kode & PIN'),
          ),
          ElevatedButton(
            style: AppTheme.primaryButtonStyle(),
            onPressed: () {
              Navigator.pop(ctx);
              onTrackNow?.call();
            },
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  @override
  State<PortalWargaScreen> createState() => _PortalWargaScreenState();
}

class _PortalWargaScreenState extends State<PortalWargaScreen> {
  final TextEditingController _kodeTrackCtrl = TextEditingController();
  final TextEditingController _pinTrackCtrl = TextEditingController();

  final TextEditingController _kategoriController = TextEditingController();
  final TextEditingController _pesanController = TextEditingController();
  final TextEditingController _namaPelaporController = TextEditingController();
  final TextEditingController _waPelaporController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;

  bool _isTracking = false;
  String? _trackError;
  Map<String, dynamic>? _trackedResult;

  List<Map<String, dynamic>> _agendaList = [];
  bool _isLoadingAgenda = true;
  String? _agendaError;

  @override
  void initState() {
    super.initState();
    if (widget.initialKodeReferensi != null) {
      _kodeTrackCtrl.text = widget.initialKodeReferensi!;
    }
    if (widget.initialPin != null) {
      _pinTrackCtrl.text = widget.initialPin!;
    }
    _loadPublicAgenda();
    if (_kodeTrackCtrl.text.isNotEmpty && _pinTrackCtrl.text.isNotEmpty) {
      _handleTrackLaporan();
    }
  }

  @override
  void dispose() {
    _kodeTrackCtrl.dispose();
    _pinTrackCtrl.dispose();
    _kategoriController.dispose();
    _pesanController.dispose();
    _namaPelaporController.dispose();
    _waPelaporController.dispose();
    super.dispose();
  }

  Future<void> _loadPublicAgenda() async {
    setState(() {
      _isLoadingAgenda = true;
      _agendaError = null;
    });
    try {
      final rows = await ApiService.fetchAgenda();
      if (!mounted) return;
      setState(() {
        _agendaList = rows;
        _isLoadingAgenda = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _agendaError = e.toString();
        _isLoadingAgenda = false;
      });
    }
  }

  Future<void> _handleTrackLaporan() async {
    final kode = _kodeTrackCtrl.text.trim();
    final pin = _pinTrackCtrl.text.trim();
    if (kode.isEmpty || pin.isEmpty) {
      setState(() {
        _trackError =
            'Masukkan Kode Referensi dan PIN Pelacakan (atau 4 digit terakhir NIK/No. WA).';
        _trackedResult = null;
      });
      return;
    }

    setState(() {
      _isTracking = true;
      _trackError = null;
      _trackedResult = null;
    });

    try {
      final data = await ApiService.trackLaporan(
        kodeReferensi: kode,
        verifikasi: pin,
      );
      if (!mounted) return;
      setState(() {
        _trackedResult = data;
        _isTracking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _trackError = e.toString();
        _isTracking = false;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _selectedImage = image;
          _selectedImageBytes = bytes;
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _showFormPengaduanDialog(BuildContext context) {
    setState(() {
      _selectedImage = null;
      _selectedImageBytes = null;
    });
    bool isSubmitting = false;
    String? formError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
            return AlertDialog(
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengaduan Masyarakat Terlindungi',
                    style: AppTheme.eyebrow(
                      size: 12,
                      color: AppTheme.warmSandDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kirim Laporan Pengaduan Privat',
                    style: AppTheme.cardTitle(
                      size: 19,
                      color: AppTheme.forestGreen,
                    ),
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(bottom: bottomInset > 0 ? 12 : 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.sageGreen,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.lock_outline_rounded,
                                size: 17, color: AppTheme.forestGreen),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Identitas, foto bukti, dan isi laporan Anda hanya dapat diakses oleh petugas resmi Pemerintah Desa Cibinuang.',
                                style: AppTheme.caption(
                                  size: 12,
                                  color: AppTheme.forestGreen,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _kategoriController,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Kategori Pengaduan *',
                          hint: 'Contoh: Jalan Desa, Drainase, Penerangan',
                          prefixIcon: Icons.category_outlined,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pesanController,
                        maxLines: 3,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Uraian & Lokasi Kejadian *',
                          hint: 'Tuliskan detail lokasi RT/RW/Dusun...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _namaPelaporController,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Nama Pelapor (Dirahasiakan dari Publik)',
                          hint: 'Opsional',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _waPelaporController,
                        keyboardType: TextInputType.phone,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Nomor WhatsApp (Opsional untuk Verifikasi)',
                          hint: '08xxxxxxxxxx',
                          prefixIcon: Icons.phone_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Lampirkan Foto Pendukung (Privat)',
                        style: AppTheme.label(
                          size: 12,
                          color: AppTheme.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            style: AppTheme.secondaryOutlineStyle(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                            onPressed: () async {
                              await _pickImage(ImageSource.camera);
                              setStateDialog(() {});
                            },
                            icon: const Icon(Icons.camera_alt_outlined,
                                size: 17),
                            label: const Text('Kamera'),
                          ),
                          OutlinedButton.icon(
                            style: AppTheme.secondaryOutlineStyle(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                            onPressed: () async {
                              await _pickImage(ImageSource.gallery);
                              setStateDialog(() {});
                            },
                            icon: const Icon(Icons.photo_library_outlined,
                                size: 17),
                            label: const Text('Galeri'),
                          ),
                        ],
                      ),
                      if (_selectedImageBytes != null) ...[
                        const SizedBox(height: 12),
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusSm),
                              child: Image.memory(
                                _selectedImageBytes!,
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Material(
                                color:
                                    AppTheme.deepForest.withValues(alpha: 0.8),
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () {
                                    setStateDialog(() {
                                      _selectedImage = null;
                                      _selectedImageBytes = null;
                                    });
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(Icons.close_rounded,
                                        size: 15, color: AppTheme.white),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (formError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          formError!,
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
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final kategori = _kategoriController.text.trim();
                          final pesan = _pesanController.text.trim();
                          if (kategori.isEmpty || pesan.isEmpty) {
                            setStateDialog(() {
                              formError =
                                  'Kategori dan uraian laporan wajib diisi.';
                            });
                            return;
                          }
                          setStateDialog(() {
                            isSubmitting = true;
                            formError = null;
                          });
                          try {
                            final created = await ApiService.submitPengaduan(
                              kategori: kategori,
                              pesan: pesan,
                              namaPelapor: _namaPelaporController.text,
                              noWa: _waPelaporController.text,
                              foto: _selectedImage,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _kategoriController.clear();
                            _pesanController.clear();
                            _namaPelaporController.clear();
                            _waPelaporController.clear();
                            setState(() {
                              _selectedImage = null;
                              _selectedImageBytes = null;
                            });

                            final kode = created['kode_referensi']?.toString() ??
                                created['kode_laporan']?.toString() ??
                                '-';
                            final pin =
                                created['pin_lacak']?.toString() ?? '-';

                            if (!mounted) return;
                            await PortalWargaScreen.showReferenceReceiptDialog(
                              this.context,
                              title: 'Laporan Pengaduan Terkirim',
                              kodeReferensi: kode,
                              pinLacak: pin,
                              onTrackNow: () {
                                setState(() {
                                  _kodeTrackCtrl.text = kode;
                                  _pinTrackCtrl.text = pin;
                                });
                                _handleTrackLaporan();
                              },
                            );
                          } catch (e) {
                            setStateDialog(() {
                              isSubmitting = false;
                              formError = e.toString();
                            });
                          }
                        },
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.white,
                          ),
                        )
                      : const Icon(Icons.send_outlined, size: 17),
                  label: const Text('Kirim Laporan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 940;

    return AppScaffold(
      currentRouteKey: 'portal',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeaderBanner(
            category: 'Pelayanan & Pengaduan Privat Warga',
            title: 'Lacak Laporan & Portal Warga',
            subtitle:
                'Pantau perkembangan permohonan surat atau pengaduan milik Anda secara privat menggunakan Kode Referensi dan PIN Pelacakan.',
            actions: [
              ElevatedButton.icon(
                style: AppTheme.warmSandButtonStyle(),
                onPressed: () => _showFormPengaduanDialog(context),
                icon: const Icon(Icons.add_comment_outlined, size: 17),
                label: const Text('Buat Pengaduan Privat'),
              ),
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  borderColor: AppTheme.white.withValues(alpha: 0.75),
                  foregroundColor: AppTheme.white,
                ),
                onPressed: () => Navigator.push(
                  context,
                  smoothPageRoute(const LayananScreen()),
                ),
                icon: const Icon(Icons.description_outlined, size: 17),
                label: const Text('Ajukan Surat Baru'),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: width < 600 ? 26 : 42),
            child: ContentContainer(
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 7,
                          child: ScrollReveal(
                            distance: 16,
                            child: _buildPrivateTrackingSection(),
                          ),
                        ),
                        const SizedBox(width: 30),
                        Expanded(
                          flex: 4,
                          child: ScrollReveal(
                            delay: const Duration(milliseconds: 90),
                            distance: 16,
                            child: _buildAgendaBoard(),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPrivateTrackingSection(),
                        const SizedBox(height: 28),
                        _buildAgendaBoard(),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivateTrackingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.white,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.sageGreen,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: AppTheme.forestGreen,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lacak Pengaduan / Permohonan Surat',
                          style: AppTheme.cardTitle(
                            size: 19,
                            color: AppTheme.forestGreen,
                          ),
                        ),
                        Text(
                          'Perlindungan privasi aktif — hanya pemegang kode referensi & verifikasi yang dapat melihat status berkas.',
                          style: AppTheme.caption(
                            size: 12.5,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _kodeTrackCtrl,
                textCapitalization: TextCapitalization.characters,
                style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                decoration: AppTheme.inputDecoration(
                  label: 'Kode Referensi Laporan / Surat',
                  hint: 'Contoh: CBN-ADU-2026-A1B2C3D4 atau CBN-SRT-...',
                  prefixIcon: Icons.confirmation_number_outlined,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pinTrackCtrl,
                onSubmitted: (_) => _handleTrackLaporan(),
                style: AppTheme.body(size: 14, color: AppTheme.inkPrimary),
                decoration: AppTheme.inputDecoration(
                  label: 'PIN Pelacakan (atau 4 Digit Terakhir NIK / WA)',
                  hint: 'Masukkan 6 digit PIN yang diterima saat pengajuan',
                  prefixIcon: Icons.pin_outlined,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(),
                  onPressed: _isTracking ? null : _handleTrackLaporan,
                  icon: _isTracking
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.white,
                          ),
                        )
                      : const Icon(Icons.manage_search_rounded, size: 20),
                  label: const Text('Periksa Status Laporan Saya'),
                ),
              ),
              if (_trackError != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.statusDangerBg,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    border: Border.all(
                      color: AppTheme.statusDanger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AppTheme.statusDanger, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _trackError!,
                          style: AppTheme.body(
                            size: 13,
                            color: AppTheme.statusDanger,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_trackedResult != null) ...[
          const SizedBox(height: 20),
          _buildTrackedDetailCard(_trackedResult!),
        ],
      ],
    );
  }

  Widget _buildTrackedDetailCard(Map<String, dynamic> data) {
    final isSurat = data['jenis_dokumen'] == 'PENGAJUAN_SURAT';
    final kode = data['kode_referensi']?.toString() ?? '-';
    final kategori = data['kategori_layanan']?.toString() ?? '-';
    final tanggal = data['tanggal_pengajuan']?.toString() ?? '-';
    final status = data['status']?.toString() ?? 'Proses';
    final tanggapan = data['tanggapan_resmi']?.toString() ?? '';
    final ringkasan = data['ringkasan_laporan']?.toString() ?? '';
    final riwayatRaw = data['riwayat'];
    final riwayat = riwayatRaw is List
        ? riwayatRaw
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : <Map<String, dynamic>>[];

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.forestGreen.withValues(alpha: 0.45)),
        boxShadow: AppTheme.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.sageGreen,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Text(
                  isSurat ? 'Permohonan Surat Warga' : 'Laporan Pengaduan Warga',
                  style: AppTheme.label(
                    size: 11.5,
                    color: AppTheme.forestGreen,
                  ),
                ),
              ),
              StatusPill(label: status),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            kategori,
            style: AppTheme.cardTitle(size: 19, color: AppTheme.inkPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Kode Referensi: $kode • Diajukan: $tanggal',
            style: AppTheme.caption(size: 12.5, color: AppTheme.inkMuted),
          ),
          if (ringkasan.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              ringkasan,
              style: AppTheme.body(size: 13.8, color: AppTheme.inkSecondary),
            ),
          ],
          if (tanggapan.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.sageGreen.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                border: Border.all(color: AppTheme.sageBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tanggapan Resmi Pemerintah Desa',
                    style: AppTheme.label(
                      size: 12,
                      color: AppTheme.forestGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tanggapan,
                    style:
                        AppTheme.body(size: 13.5, color: AppTheme.inkPrimary),
                  ),
                ],
              ),
            ),
          ],
          if (riwayat.isNotEmpty) ...[
            const Divider(height: 28),
            Text(
              'Riwayat Perkembangan Status',
              style: AppTheme.cardTitle(size: 15, color: AppTheme.forestGreen),
            ),
            const SizedBox(height: 12),
            ...riwayat.reversed.map((step) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: AppTheme.forestGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            children: [
                              Text(
                                step['status']?.toString() ?? '-',
                                style: AppTheme.label(
                                  size: 12.5,
                                  color: AppTheme.inkPrimary,
                                ),
                              ),
                              Text(
                                step['waktu']?.toString() ?? '',
                                style: AppTheme.caption(size: 11.5),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            step['keterangan']?.toString() ?? '',
                            style: AppTheme.body(
                              size: 13,
                              color: AppTheme.inkSecondary,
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
        ],
      ),
    );
  }

  Widget _buildAgendaBoard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.sageGreen,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.sageBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_note_outlined,
                  color: AppTheme.forestGreen, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Agenda Kegiatan Desa',
                  style: AppTheme.eyebrow(
                    size: 13,
                    color: AppTheme.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Jadwal musyawarah, kerja bakti, dan kegiatan terbuka warga.',
            style: AppTheme.body(size: 13, color: AppTheme.inkSecondary),
          ),
          const SizedBox(height: 16),
          if (_isLoadingAgenda)
            const LoadingStatePanel(label: 'Memuat agenda...')
          else if (_agendaError != null)
            ApiErrorPanel(message: _agendaError!, onRetry: _loadPublicAgenda)
          else if (_agendaList.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.white,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Text(
                'Belum ada jadwal agenda desa terdekat.',
                style: AppTheme.body(size: 13, color: AppTheme.inkMuted),
              ),
            )
          else
            ..._agendaList.map((a) {
              final judul = a['judul']?.toString() ?? '-';
              final waktu = a['waktu_label']?.toString() ?? '-';
              final lokasi = a['lokasi']?.toString() ?? '';
              final deskripsi = a['deskripsi']?.toString() ?? '';
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppTheme.white,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.sageBorder),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        height: 3.5,
                        color: AppTheme.warmSand,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              judul,
                              style: AppTheme.cardTitle(
                                size: 15,
                                color: AppTheme.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 2),
                                  child: Icon(Icons.schedule_rounded,
                                      size: 14, color: AppTheme.forestGreen),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    waktu,
                                    style: AppTheme.body(
                                      size: 12.5,
                                      color: AppTheme.forestGreen,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (lokasi.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(Icons.place_outlined,
                                        size: 14, color: AppTheme.inkMuted),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      lokasi,
                                      style: AppTheme.body(
                                          size: 12.5,
                                          color: AppTheme.inkSecondary),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (deskripsi.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                deskripsi,
                                style: AppTheme.body(
                                    size: 12.5, color: AppTheme.inkMuted),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
