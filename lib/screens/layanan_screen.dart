import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/scroll_motion.dart';
import 'portal_warga_screen.dart';

class LayananScreen extends StatefulWidget {
  const LayananScreen({super.key});

  @override
  State<LayananScreen> createState() => _LayananScreenState();
}

class _LayananScreenState extends State<LayananScreen> {
  List<Map<String, dynamic>> _jenisSuratList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadJenisSurat();
  }

  Future<void> _loadJenisSurat() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchJenisSurat();
      if (!mounted) return;
      setState(() {
        _jenisSuratList = data;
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

  IconData _serviceIcon(String? kode, String nama) {
    final k = (kode ?? nama).toUpperCase();
    if (k.contains('DOMISILI')) return Icons.home_work_outlined;
    if (k.contains('SKU') || k.contains('USAHA')) return Icons.storefront_outlined;
    if (k.contains('SKTM')) return Icons.volunteer_activism_outlined;
    return Icons.description_outlined;
  }

  void _showFormPengajuan(BuildContext context, String jenisSurat) {
    final outerContext = this.context;
    final namaController = TextEditingController();
    final nikController = TextEditingController();
    final waController = TextEditingController();
    final keperluanController = TextEditingController();
    bool isSubmitting = false;
    String? formError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
            return AlertDialog(
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
              titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
              contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
              actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Formulir Layanan Surat',
                    style: AppTheme.eyebrow(
                      size: 12,
                      color: AppTheme.warmSandDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pengajuan $jenisSurat',
                    style: AppTheme.heading(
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
                      Text(
                        'Pastikan data sesuai KTP/KK warga Desa Cibinuang agar verifikasi perangkat desa berjalan cepat.',
                        style: AppTheme.body(
                          size: 13,
                          color: AppTheme.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: namaController,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Nama Lengkap Pemohon',
                          hint: 'Sesuai KTP',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: nikController,
                        keyboardType: TextInputType.number,
                        maxLength: 16,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'NIK / Nomor KTP (16 digit)',
                          hint: '3208xxxxxxxxxxxx',
                          prefixIcon: Icons.badge_outlined,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: waController,
                        keyboardType: TextInputType.phone,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Nomor WhatsApp / Telepon Aktif',
                          hint: '08xxxxxxxxxx',
                          prefixIcon: Icons.phone_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: keperluanController,
                        maxLines: 3,
                        style: AppTheme.body(
                            size: 14, color: AppTheme.inkPrimary),
                        decoration: AppTheme.inputDecoration(
                          label: 'Keperluan / Alasan Pengajuan Surat',
                          hint: 'Tuliskan tujuan penggunaan surat...',
                        ),
                      ),
                      if (formError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.statusDangerBg,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSm),
                          ),
                          child: Text(
                            formError!,
                            style: AppTheme.body(
                              size: 12.5,
                              color: AppTheme.statusDanger,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSubmitting ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  style: AppTheme.primaryButtonStyle(),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final nama = namaController.text.trim();
                          final nik = nikController.text.trim();
                          final wa = waController.text.trim();
                          final keperluan = keperluanController.text.trim();

                          if (nama.isEmpty ||
                              nik.isEmpty ||
                              wa.isEmpty ||
                              keperluan.isEmpty) {
                            setStateDialog(() {
                              formError = 'Semua field wajib diisi.';
                            });
                            return;
                          }

                          setStateDialog(() {
                            isSubmitting = true;
                            formError = null;
                          });

                          try {
                            final created = await ApiService.submitSurat(
                              jenisSurat: jenisSurat,
                              namaLengkap: nama,
                              nik: nik,
                              noWa: wa,
                              keperluan: keperluan,
                            );
                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);
                            final kode = created['kode_referensi']?.toString() ??
                                created['kode_surat']?.toString() ??
                                '-';
                            final pin =
                                created['pin_lacak']?.toString() ?? '-';
                            if (!outerContext.mounted) return;
                            await PortalWargaScreen.showReferenceReceiptDialog(
                              outerContext,
                              title: 'Permohonan Surat Terkirim',
                              kodeReferensi: kode,
                              pinLacak: pin,
                              onTrackNow: () {
                                if (!outerContext.mounted) return;
                                Navigator.push(
                                  outerContext,
                                  smoothPageRoute(
                                    PortalWargaScreen(
                                      initialKodeReferensi: kode,
                                      initialPin: pin,
                                    ),
                                  ),
                                );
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
                  label: const Text('Kirim Permohonan'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      namaController.dispose();
      nikController.dispose();
      waController.dispose();
      keperluanController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 920;

    return AppScaffold(
      currentRouteKey: 'layanan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeaderBanner(
            category: 'Pelayanan Administrasi Publik',
            title: 'Layanan Pengajuan Surat Mandiri',
            subtitle:
                'Ajukan surat pengantar dan keterangan desa dari rumah. Pantau status verifikasi hingga surat siap diambil di loket Balai Desa Cibinuang.',
            actions: [
              ElevatedButton.icon(
                style: AppTheme.warmSandButtonStyle(),
                onPressed: () {
                  Navigator.push(
                    context,
                    smoothPageRoute(const PortalWargaScreen()),
                  );
                },
                icon: const Icon(Icons.track_changes_rounded, size: 17),
                label: const Text('Lacak Status Pengajuan di Portal Warga'),
              ),
            ],
          ),

          // Alur Pelayanan 3 Langkah
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppTheme.white,
              border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
            ),
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: ContentContainer(
              child: isDesktop
                  ? Row(
                      children: [
                        Expanded(
                          child: _buildStepItem(
                            '01',
                            'Pilih Jenis Surat & Isi Data',
                            'Lengkapi NIK, nomor WhatsApp aktif, serta tujuan permohonan.',
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildStepItem(
                            '02',
                            'Verifikasi Perangkat Desa',
                            'Aparatur memeriksa berkas dan menerbitkan kode pelacakan.',
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildStepItem(
                            '03',
                            'Surat Siap Diambil',
                            'Pantau status "Siap" di Portal Warga dan ambil dokumen di Balai Desa.',
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _buildStepItem(
                          '01',
                          'Pilih Jenis Surat & Isi Data',
                          'Lengkapi NIK, nomor WhatsApp aktif, serta tujuan permohonan.',
                        ),
                        const SizedBox(height: 12),
                        _buildStepItem(
                          '02',
                          'Verifikasi Perangkat Desa',
                          'Aparatur memeriksa berkas dan menerbitkan kode pelacakan.',
                        ),
                        const SizedBox(height: 12),
                        _buildStepItem(
                          '03',
                          'Surat Siap Diambil',
                          'Pantau status "Siap" di Portal Warga dan ambil dokumen di Balai Desa.',
                        ),
                      ],
                    ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeading(
                    eyebrow: 'Katalog Layanan Administrasi',
                    title: 'Daftar Surat yang Dapat Diajukan Online',
                  ),
                  const SizedBox(height: 24),
                  if (_isLoading)
                    const LoadingStatePanel(
                        label: 'Memuat katalog layanan surat...')
                  else if (_errorMessage != null)
                    ApiErrorPanel(
                      message: _errorMessage!,
                      onRetry: _loadJenisSurat,
                    )
                  else if (_jenisSuratList.isEmpty)
                    const EmptyStatePanel(
                      icon: Icons.description_outlined,
                      title: 'Layanan Surat Belum Tersedia',
                      subtitle:
                          'Daftar jenis surat belum dikonfigurasi pada server desa.',
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final maxW = constraints.maxWidth;
                        final cols = maxW >= 900 ? 3 : (maxW >= 580 ? 2 : 1);
                        final tileW = (maxW - ((cols - 1) * 18)) / cols;

                        return Wrap(
                          spacing: 18,
                          runSpacing: 18,
                          children: List.generate(_jenisSuratList.length, (i) {
                            final item = _jenisSuratList[i];
                            final title = item['nama']?.toString() ?? '-';
                            final kode = item['kode']?.toString();
                            final desc = item['deskripsi']?.toString() ?? '';
                            return SizedBox(
                              width: tileW,
                              child: ScrollReveal(
                                delay: Duration(milliseconds: 65 * i),
                                distance: 16,
                                child: _buildServiceDeskItem(
                                  context,
                                  kode: kode,
                                  title: title,
                                  description: desc,
                                ),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem(String step, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.sageGreen,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          child: Text(
            step,
            style: AppTheme.label(
              size: 12,
              color: AppTheme.forestGreen,
              weight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.heading(size: 14.5, color: AppTheme.inkPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: AppTheme.body(
                  size: 12.5,
                  color: AppTheme.inkSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServiceDeskItem(
    BuildContext context, {
    required String? kode,
    required String title,
    required String description,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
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
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.sageGreen,
                          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Icon(
                          _serviceIcon(kode, title),
                          color: AppTheme.forestGreen,
                          size: 22,
                        ),
                      ),
                      if (kode != null && kode.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.cream,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSm),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: Text(
                            kode,
                            style: AppTheme.label(
                              size: 10.5,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    style: AppTheme.heading(size: 18, color: AppTheme.inkPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: AppTheme.body(
                      size: 13.5,
                      color: AppTheme.inkSecondary,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: AppTheme.primaryButtonStyle(),
                      onPressed: () => _showFormPengajuan(context, title),
                      icon: const Icon(Icons.edit_document, size: 17),
                      label: const Text('Ajukan Surat Ini'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
