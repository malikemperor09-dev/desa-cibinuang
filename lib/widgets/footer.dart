import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'navbar.dart';

class Footer extends StatefulWidget {
  final String currentRouteKey;

  const Footer({
    super.key,
    this.currentRouteKey = '',
  });

  @override
  State<Footer> createState() => _FooterState();
}

class _FooterState extends State<Footer> {
  static Map<String, dynamic>? _cachedReleaseInfo;
  static bool _hasFetched = false;

  Map<String, dynamic>? _releaseInfo = _cachedReleaseInfo;

  @override
  void initState() {
    super.initState();
    _ensureApkInfoLoaded();
  }

  Future<void> _ensureApkInfoLoaded() async {
    if (ApiConfig.apkDownloadOverrideUrl.trim().isNotEmpty) {
      final info = {
        'available': true,
        'version': '1.0.0 (Build 1)',
        'size_label': '',
        'download_url': ApiConfig.apkDownloadOverrideUrl.trim(),
      };
      _cachedReleaseInfo = info;
      if (mounted) setState(() => _releaseInfo = info);
      return;
    }

    if (_hasFetched && _cachedReleaseInfo != null) return;
    _hasFetched = true;

    try {
      final info = await ApiService.fetchAppReleaseInfo();
      _cachedReleaseInfo = info;
      if (mounted) setState(() => _releaseInfo = info);
    } catch (_) {
      // Hanya tampilkan tombol unduh apabila file APK statis benar-benar ada (HTTP 200 + Content-Type APK/octet-stream)
      if (kIsWeb) {
        try {
          final staticUri = Uri.base.resolve('/downloads/desa-cibinuang-release.apk');
          final headRes = await http
              .head(staticUri)
              .timeout(const Duration(seconds: 5));
          final ct = (headRes.headers['content-type'] ?? '').toLowerCase();
          final isRealBinary = headRes.statusCode == 200 &&
              !ct.contains('text/html');
          if (isRealBinary) {
            final lenBytes = int.tryParse(headRes.headers['content-length'] ?? '');
            final sizeLabel = lenBytes != null && lenBytes > 0
                ? '${(lenBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
                : 'APK Release';
            final verified = {
              'available': true,
              'version': '1.0.0 (Build 1)',
              'size_label': sizeLabel,
              'download_url': staticUri.toString(),
              'is_static_web_path': true,
            };
            _cachedReleaseInfo = verified;
            if (mounted) setState(() => _releaseInfo = verified);
            return;
          }
        } catch (_) {
          // Biarkan available: false agar tidak menampilkan tautan unduhan yang rusak
        }
      }
      final unavailable = {
        'available': false,
        'version': '1.0.0',
        'size_label': '',
        'download_url': null,
      };
      _cachedReleaseInfo = unavailable;
      if (mounted) setState(() => _releaseInfo = unavailable);
    }
  }

  String? _resolveApkUrl() {
    final raw = _releaseInfo?['download_url']?.toString() ?? '';
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    if (_releaseInfo?['is_static_web_path'] == true && kIsWeb) {
      return Uri.base.resolve(raw).toString();
    }
    return ApiService.resolveDownloadUrl(raw);
  }

  void _showAndroidInstallGuideDialog(BuildContext context, String? apkUrl) {
    final version = _releaseInfo?['version']?.toString() ?? '1.0.0';
    final sizeLabel = _releaseInfo?['size_label']?.toString() ?? '';
    final isAvailable = _releaseInfo?['available'] == true && apkUrl != null;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.sageGreen,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: const Icon(
                Icons.android_rounded,
                color: AppTheme.forestGreen,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Panduan Instalasi Aplikasi Android',
                style:
                    AppTheme.cardTitle(size: 18, color: AppTheme.forestGreen),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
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
                    'Aplikasi Resmi Pemerintah Desa Cibinuang\n'
                    'Versi: v$version${sizeLabel.isNotEmpty ? ' • Ukuran: $sizeLabel' : ''}',
                    style: AppTheme.body(
                      size: 13,
                      color: AppTheme.inkPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Langkah Pemasangan di Smartphone Android:',
                  style:
                      AppTheme.cardTitle(size: 14.5, color: AppTheme.inkPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  '1. Tekan tombol "Unduh APK Sekarang" di bawah.\n'
                  '2. Buka file APK yang telah selesai diunduh pada ponsel Android Anda.\n'
                  '3. Jika muncul peringatan sistem Android, izinkan opsi "Instal aplikasi dari sumber ini" (Browser Anda).\n'
                  '4. Tunggu proses instalasi selesai lalu buka aplikasi Desa Cibinuang.',
                  style: AppTheme.body(
                    size: 13.2,
                    color: AppTheme.inkSecondary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.statusWarningBg,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    border: Border.all(
                      color: AppTheme.statusWarning.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.security_rounded,
                        size: 18,
                        color: AppTheme.statusWarning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Peringatan Keamanan: Hanya unduh file APK resmi melalui website Pemerintah Desa Cibinuang ini. Jangan pernah membagikan kata sandi atau PIN pelacakan laporan kepada pihak tidak dikenal.',
                          style: AppTheme.caption(
                            size: 12,
                            color: AppTheme.inkPrimary,
                          ),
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
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          if (isAvailable)
            ElevatedButton.icon(
              style: AppTheme.primaryButtonStyle(),
              onPressed: () async {
                Navigator.pop(ctx);
                final uri = Uri.parse(apkUrl);
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.download_rounded, size: 17),
              label: const Text('Unduh APK Sekarang'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 980;
    final isTablet = width >= 620 && width < 980;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppTheme.forestGreen,
        border: Border(
          top: BorderSide(color: AppTheme.warmSand, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ContentContainer(
            padding: EdgeInsets.symmetric(
              horizontal: width >= 1024 ? 36 : (width >= 640 ? 24 : 16),
              vertical: isDesktop ? 46 : 32,
            ),
            child: isDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: _buildIdentityCol()),
                      const SizedBox(width: 30),
                      Expanded(flex: 3, child: _buildQuickLinksCol(context)),
                      const SizedBox(width: 24),
                      Expanded(flex: 3, child: _buildPublicServiceCol(context)),
                      const SizedBox(width: 24),
                      Expanded(flex: 4, child: _buildOfficeAndAndroidCol(context)),
                    ],
                  )
                : isTablet
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildIdentityCol()),
                              const SizedBox(width: 28),
                              Expanded(
                                  child: _buildOfficeAndAndroidCol(context)),
                            ],
                          ),
                          const SizedBox(height: 28),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildQuickLinksCol(context)),
                              const SizedBox(width: 28),
                              Expanded(child: _buildPublicServiceCol(context)),
                            ],
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildIdentityCol(),
                          const SizedBox(height: 24),
                          _buildQuickLinksCol(context),
                          const SizedBox(height: 22),
                          _buildPublicServiceCol(context),
                          const SizedBox(height: 22),
                          _buildOfficeAndAndroidCol(context),
                        ],
                      ),
          ),
          Container(
            width: double.infinity,
            color: AppTheme.deepForest,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            child: ContentContainer(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: 6,
                spacing: 16,
                children: [
                  Text(
                    '© 2026 Pemerintah Desa Cibinuang, Kecamatan Kuningan, Kabupaten Kuningan.',
                    style: AppTheme.body(
                      size: 12,
                      color: AppTheme.sageGreen.withValues(alpha: 0.72),
                    ),
                  ),
                  Text(
                    'Sistem Informasi & Pelayanan Publik Terpadu',
                    style: AppTheme.body(
                      size: 12,
                      color: AppTheme.warmSand.withValues(alpha: 0.9),
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentityCol() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.white,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Image.network(
                AppTheme.kuninganLogoUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.account_balance_rounded,
                  color: AppTheme.forestGreen,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pemerintah Desa Cibinuang',
                    style: AppTheme.cardTitle(
                      size: 16,
                      color: AppTheme.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Kecamatan Kuningan, Kabupaten Kuningan',
                    style: AppTheme.body(
                      size: 12,
                      color: AppTheme.warmSand,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Portal informasi resmi, transparansi tata kelola pemerintahan, layanan surat administrasi mandiri, dan pelacakan pengaduan privat masyarakat Desa Cibinuang.',
          style: AppTheme.body(
            size: 13,
            color: AppTheme.sageGreen.withValues(alpha: 0.82),
            height: 1.6,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickLinksCol(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jelajahi Desa',
          style: AppTheme.eyebrow(
            size: 12,
            color: AppTheme.warmSand,
          ),
        ),
        const SizedBox(height: 12),
        _footerLink(context, 'Profil & Sejarah Desa', 'profil'),
        _footerLink(context, 'Struktur Pemerintahan', 'pemerintahan'),
        _footerLink(context, 'Lembaga Kemasyarakatan', 'lembaga'),
        _footerLink(context, 'Kabar & Berita Desa', 'berita'),
        _footerLink(context, 'Peta Wilayah Cibinuang', 'peta'),
      ],
    );
  }

  Widget _buildPublicServiceCol(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pelayanan Publik',
          style: AppTheme.eyebrow(
            size: 12,
            color: AppTheme.warmSand,
          ),
        ),
        const SizedBox(height: 12),
        _footerLink(context, 'Pengajuan Surat Online', 'layanan'),
        _footerLink(context, 'Lacak Pengaduan / Laporan', 'portal'),
        _footerLink(context, 'Buat Pengaduan Privat', 'portal'),
        _footerLink(context, 'Scan QR Absensi Perangkat', 'absensi'),
        _footerLink(context, 'Dashboard Administrator', 'admin'),
      ],
    );
  }

  Widget _buildOfficeAndAndroidCol(BuildContext context) {
    final apkUrl = _resolveApkUrl();
    final isApkAvailable = _releaseInfo?['available'] == true && apkUrl != null;
    final versionLabel = _releaseInfo?['version']?.toString() ?? '1.0.0';
    final sizeLabel = _releaseInfo?['size_label']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Balai Desa Cibinuang',
          style: AppTheme.eyebrow(
            size: 12,
            color: AppTheme.warmSand,
          ),
        ),
        const SizedBox(height: 12),
        _infoRow(
          Icons.location_on_outlined,
          'Balai Desa Cibinuang, Kec. Kuningan, Kab. Kuningan, Jawa Barat',
        ),
        const SizedBox(height: 7),
        _infoRow(Icons.call_outlined, '(0232) 123456'),
        const SizedBox(height: 7),
        _infoRow(Icons.mail_outline_rounded, 'pemdes@cibinuang.desa.id'),
        const SizedBox(height: 16),

        // Bagian Kecil Footer: Unduh Aplikasi Android (HANYA muncul di Footer)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.deepForest.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: AppTheme.warmSand.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.android_rounded,
                    size: 18,
                    color: AppTheme.warmSand,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Unduh Aplikasi Android',
                      style: AppTheme.cardTitle(
                        size: 13.5,
                        color: AppTheme.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isApkAvailable
                    ? 'Versi v$versionLabel${sizeLabel.isNotEmpty ? ' • $sizeLabel' : ''}'
                    : 'Versi v$versionLabel • Paket APK belum tersedia di server ini',
                style: AppTheme.caption(
                  size: 11.5,
                  color: AppTheme.sageGreen.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      style: isApkAvailable
                          ? AppTheme.warmSandButtonStyle(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 13, vertical: 6),
                            )
                          : ElevatedButton.styleFrom(
                              backgroundColor:
                                  AppTheme.white.withValues(alpha: 0.12),
                              foregroundColor: AppTheme.sageGreen,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusSm),
                              ),
                            ),
                      onPressed: isApkAvailable
                          ? () async {
                              final uri = Uri.parse(apkUrl);
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          : null,
                      icon: Icon(
                        isApkAvailable
                            ? Icons.android_rounded
                            : Icons.hourglass_empty_rounded,
                        size: 16,
                      ),
                      label: Text(
                        isApkAvailable
                            ? 'Download untuk Android'
                            : 'APK Belum Tersedia',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () =>
                        _showAndroidInstallGuideDialog(context, apkUrl),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 4),
                      child: Text(
                        'Panduan & Keamanan',
                        style: AppTheme.caption(
                          size: 11.5,
                          color: AppTheme.warmSand,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _footerLink(BuildContext context, String label, String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => Navbar.navigateToKey(
          context,
          key,
          currentKey: widget.currentRouteKey,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chevron_right_rounded,
              size: 15,
              color: AppTheme.warmSand.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: AppTheme.body(
                  size: 13,
                  color: AppTheme.sageGreen.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: AppTheme.warmSand),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppTheme.body(
              size: 12.8,
              color: AppTheme.sageGreen.withValues(alpha: 0.86),
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}
