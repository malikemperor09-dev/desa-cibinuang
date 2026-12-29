import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import '../services/weather_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/desa_image.dart';
import '../widgets/hero_section.dart';
import '../widgets/info_section.dart';
import '../widgets/page_transitions.dart';
import '../widgets/scroll_motion.dart';
import '../widgets/umkm_catalog_section.dart';
import '../widgets/village_gallery_section.dart';
import '../widgets/weather_widgets.dart';
import 'absensi_screen.dart';
import 'admin_dashboard_screen.dart';
import 'layanan_screen.dart';
import 'lembaga_desa_screen.dart';
import 'lembaga_detail_screen.dart';
import 'pemerintahan_screen.dart';
import 'peta_desa_screen.dart';
import 'portal_warga_screen.dart';
import 'profil_desa_screen.dart';

/// Halaman Beranda Utama Desa Cibinuang dengan ritme visual editorial,
/// Katalog UMKM Horizontal Scrolling berinteraksi 3D, serta animasi Scroll Reveal & Parallax halus:
/// 1. Header & Navigasi (via AppScaffold)
/// 2. Hero Section (Parallax & atmosfer cuaca dinamis)
/// 3. Akses Cepat Menuju Layanan Utama
/// 4. Informasi Cuaca Desa (Open-Meteo Live)
/// 5. Berita Terbaru (Editorial asimetris)
/// 6. Katalog UMKM Desa Cibinuang (Horizontal scrolling + 3D perspective tilt)
/// 7. Profil Singkat Desa (2 kolom + Parallax gambar sawah)
/// 8. Statistik dan Informasi Desa (Pita angka demografi Forest Green)
/// 9. Informasi Pemerintahan dan Lembaga (Split directory)
/// 10. Peta Lokasi Desa & Footer
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _profil;
  List<Map<String, dynamic>> _pemerintahan = [];
  List<Map<String, dynamic>> _lembaga = [];
  bool _isLoadingData = true;
  String? _dataError;

  @override
  void initState() {
    super.initState();
    _loadHomepageCivicData();
  }

  Future<void> _loadHomepageCivicData() async {
    setState(() {
      _isLoadingData = true;
      _dataError = null;
    });
    try {
      final results = await Future.wait([
        ApiService.fetchProfil(),
        ApiService.fetchPemerintahan(),
        ApiService.fetchLembaga(),
      ]);
      if (!mounted) return;
      setState(() {
        _profil = results[0] as Map<String, dynamic>;
        _pemerintahan = results[1] as List<Map<String, dynamic>>;
        _lembaga = results[2] as List<Map<String, dynamic>>;
        _isLoadingData = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dataError = e.toString();
        _isLoadingData = false;
      });
    }
  }

  IconData _statIcon(String? key) {
    switch (key) {
      case 'people':
        return Icons.groups_2_outlined;
      case 'landscape':
        return Icons.terrain_outlined;
      case 'home':
        return Icons.cottage_outlined;
      case 'local_library':
        return Icons.insights_rounded;
      case 'home_work':
        return Icons.holiday_village_outlined;
      case 'nature_people':
        return Icons.account_tree_outlined;
      default:
        return Icons.analytics_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRouteKey: 'beranda',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 2. HERO SECTION
          const HeroSection(),

          // 3. AKSES CEPAT LAYANAN UTAMA
          _buildQuickAccessStrip(context),

          // 4. INFORMASI CUACA DESA (Open-Meteo Aktual)
          Padding(
            padding: const EdgeInsets.only(top: 38, bottom: 14),
            child: ContentContainer(
              child: ScrollReveal(
                distance: 18,
                child: VillageWeatherSection(
                  controller: WeatherService.instance,
                ),
              ),
            ),
          ),

          // 5. BERITA TERBARU
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 44),
            child: ContentContainer(
              child: InfoSection(),
            ),
          ),

          // 6. KATALOG UMKM DESA CIBINUANG (Horizontal Scrolling + 3D Tilt)
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.warmSandLight.withValues(alpha: 0.55),
              border: const Border(
                top: BorderSide(color: AppTheme.borderSubtle),
                bottom: BorderSide(color: AppTheme.borderSubtle),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 54),
            child: const ScrollReveal(
              distance: 20,
              child: UmkmCatalogSection(),
            ),
          ),

          // 7. PROFIL SINGKAT DESA (Komposisi Editorial Dua Kolom + Parallax)
          Container(
            width: double.infinity,
            color: AppTheme.white,
            padding: const EdgeInsets.symmetric(vertical: 56),
            child: ContentContainer(
              child: _buildVillageProfileSection(context),
            ),
          ),

          // 7B. GALERI & DOKUMENTASI VISUAL DESA CIBINUANG (Dikelola dari Admin, Lightbox Internal)
          Container(
            width: double.infinity,
            color: AppTheme.cream,
            padding: const EdgeInsets.only(bottom: 52),
            child: const ContentContainer(
              child: VillageGallerySection(),
            ),
          ),

          // 8. STATISTIK DAN INFORMASI DESA (Pita Angka Demografi Forest Green)
          _buildStatisticsBand(context),

          // 9. INFORMASI PEMERINTAHAN DAN LEMBAGA (Layout Split Non-Kartu Seragam)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 56),
            child: ContentContainer(
              child: _buildGovernanceAndInstitutionsSection(context),
            ),
          ),

          // 10. PETA LOKASI DESA
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.sageGreen.withValues(alpha: 0.65),
              border: const Border(
                top: BorderSide(color: AppTheme.sageBorder),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 54),
            child: ContentContainer(
              child: ScrollReveal(
                distance: 20,
                child: _buildMapPreviewSection(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== 3. AKSES CEPAT LAYANAN UTAMA ====================
  Widget _buildQuickAccessStrip(BuildContext context) {
    final services = [
      _QuickServiceItem(
        icon: Icons.description_outlined,
        title: 'Pengajuan Surat',
        subtitle: 'Domisili, SKU & SKTM online',
        onTap: () =>
            Navigator.push(context, smoothPageRoute(const LayananScreen())),
      ),
      _QuickServiceItem(
        icon: Icons.fact_check_outlined,
        title: 'Portal & Lacak Surat',
        subtitle: 'Pantau status berkas & agenda',
        onTap: () =>
            Navigator.push(context, smoothPageRoute(const PortalWargaScreen())),
      ),
      _QuickServiceItem(
        icon: Icons.campaign_outlined,
        title: 'Pengaduan Warga',
        subtitle: 'Sampaikan aspirasi & foto bukti',
        onTap: () =>
            Navigator.push(context, smoothPageRoute(const PortalWargaScreen())),
      ),
      _QuickServiceItem(
        icon: Icons.map_outlined,
        title: 'Peta Wilayah Desa',
        subtitle: 'Lokasi balai & batas administrasi',
        onTap: () =>
            Navigator.push(context, smoothPageRoute(const PetaDesaScreen())),
      ),
      _QuickServiceItem(
        icon: Icons.badge_outlined,
        title: 'Presensi Perangkat',
        subtitle: 'Portal kehadiran GPS aparatur',
        onTap: () =>
            Navigator.push(context, smoothPageRoute(const AbsensiScreen())),
      ),
      _QuickServiceItem(
        icon: Icons.space_dashboard_outlined,
        title: 'Dashboard Admin',
        subtitle: 'Kelola surat, pengaduan & berita',
        onTap: () => Navigator.push(
            context, smoothPageRoute(const AdminDashboardScreen())),
      ),
    ];

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppTheme.white,
        border: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: ContentContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isDesktop = width >= 980;
            final isTablet = width >= 580 && width < 980;

            if (isDesktop) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < services.length; i++) ...[
                      if (i > 0)
                        Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          color: AppTheme.borderSubtle,
                        ),
                      Expanded(
                        child: ScrollReveal(
                          delay: Duration(milliseconds: 45 * i),
                          distance: 12,
                          child: _buildQuickServiceTile(
                            services[i],
                            compact: true,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }

            final cols = isTablet ? 3 : 2;
            final itemWidth = (width - ((cols - 1) * 12)) / cols;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: List.generate(services.length, (i) {
                return SizedBox(
                  width: itemWidth,
                  child: ScrollReveal(
                    delay: Duration(milliseconds: 40 * i),
                    distance: 12,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.cream,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: _buildQuickServiceTile(services[i]),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }

  Widget _buildQuickServiceTile(_QuickServiceItem item,
      {bool compact = false}) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      onTap: item.onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: 12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(compact ? 7 : 9),
              decoration: BoxDecoration(
                color: AppTheme.sageGreen,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Icon(
                item.icon,
                size: compact ? 18 : 20,
                color: AppTheme.forestGreen,
              ),
            ),
            SizedBox(width: compact ? 9 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppTheme.cardTitle(
                      size: compact ? 13.5 : 14.5,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    style: AppTheme.caption(
                      size: compact ? 11.5 : 12,
                      color: AppTheme.inkMuted,
                      height: 1.35,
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

  // ==================== 7. PROFIL SINGKAT DESA ====================
  Widget _buildVillageProfileSection(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 880;

    final sejarah = _profil?['sejarah']?.toString() ??
        'Desa Cibinuang terletak di Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat. Berakar dari tradisi masyarakat agraris yang menjunjung tinggi kegotongroyongan, kelestarian lingkungan, serta pelayanan publik yang ramah dan terbuka.';
    final visi = _profil?['visi']?.toString() ??
        'Terwujudnya Desa Cibinuang yang Mandiri, Sejahtera, Berbudaya, dan Unggul dalam Pelayanan Publik.';

    final visualBlock = ScrollReveal(
      direction: isDesktop ? RevealDirection.left : RevealDirection.up,
      distance: 20,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Stack(
          children: [
            SizedBox(
              height: isDesktop ? 370 : 250,
              width: double.infinity,
              child: ClipRect(
                child: ParallaxLayer(
                  speed: 0.08,
                  maxShift: 22,
                  child: Transform.scale(
                    scale: 1.12,
                    child: ListenableBuilder(
                      listenable: GalleryPhotoCache.instance,
                      builder: (context, _) {
                        final url = GalleryPhotoCache.instance
                            .resolvePlacementUrl(
                                'profil', AppTheme.paddyFieldPhotoUrl);
                        return DesaImage(
                          imageUrl: url,
                          title: 'Profil Wilayah Desa Cibinuang',
                          enableLightboxOnTap: true,
                          fit: BoxFit.cover,
                          cacheWidth: 1100,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              right: 16,
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.deepForest.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        height: 3,
                        color: AppTheme.warmSand,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Visi Pemerintah Desa',
                              style: AppTheme.eyebrow(
                                size: 11.5,
                                color: AppTheme.warmSand,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '“$visi”',
                              style: AppTheme.body(
                                size: 13,
                                color: AppTheme.white,
                                height: 1.48,
                                weight: FontWeight.w500,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final narrativeBlock = ScrollReveal(
      delay: const Duration(milliseconds: 100),
      direction: isDesktop ? RevealDirection.right : RevealDirection.up,
      distance: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            eyebrow: 'Mengenal Desa Cibinuang',
            title: 'Harmoni Alam Agraris dan Tata Kelola Desa Terbuka',
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppTheme.maxReadingWidth),
            child: Text(
              sejarah,
              style: AppTheme.body(
                size: 15,
                color: AppTheme.inkSecondary,
                height: 1.76,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.cream,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              children: [
                const Icon(Icons.place_outlined,
                    color: AppTheme.forestGreen, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Wilayah administratif: ${_profil?['kecamatan'] ?? 'Kecamatan Kuningan'}, ${_profil?['kabupaten'] ?? 'Kabupaten Kuningan'}, ${_profil?['provinsi'] ?? 'Jawa Barat'}',
                    style: AppTheme.body(
                      size: 13.5,
                      color: AppTheme.inkPrimary,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton.icon(
            style: AppTheme.primaryButtonStyle(),
            onPressed: () => Navigator.push(
                context, smoothPageRoute(const ProfilDesaScreen())),
            icon: const Icon(Icons.menu_book_outlined, size: 17),
            label: const Text('Sejarah & Visi Misi Lengkap'),
          ),
        ],
      ),
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          visualBlock,
          const SizedBox(height: 28),
          narrativeBlock,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 5, child: visualBlock),
        const SizedBox(width: 48),
        Expanded(flex: 6, child: narrativeBlock),
      ],
    );
  }

  // ==================== 8. STATISTIK DAN INFORMASI DESA ====================
  Widget _buildStatisticsBand(BuildContext context) {
    final statsRaw = (_profil?['statistik'] as List?) ?? [];
    final stats =
        statsRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final isMobile = MediaQuery.sizeOf(context).width < 640;

    return Container(
      width: double.infinity,
      color: AppTheme.forestGreen,
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: ContentContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScrollReveal(
              distance: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Data & Demografi Wilayah',
                    style: AppTheme.eyebrow(color: AppTheme.warmSand),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gambaran Statistik Desa Cibinuang',
                    style: AppTheme.sectionTitle(
                      isMobile: isMobile,
                      color: AppTheme.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            if (_isLoadingData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.warmSand),
                ),
              )
            else if (stats.isEmpty)
              Text(
                _dataError ??
                    'Data statistik demografi desa belum dapat ditampilkan dari server.',
                style: AppTheme.body(color: AppTheme.sageGreen),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final cols = w >= 980 ? 6 : (w >= 620 ? 3 : 2);
                  final tileW = (w - ((cols - 1) * 16)) / cols;

                  return Wrap(
                    spacing: 16,
                    runSpacing: 20,
                    children: List.generate(stats.length, (index) {
                      final item = stats[index];
                      return SizedBox(
                        width: tileW,
                        child: ScrollReveal(
                          delay: Duration(milliseconds: 55 * index),
                          distance: 14,
                          child: Container(
                            padding: const EdgeInsets.only(
                                left: 14, top: 4, bottom: 4),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color:
                                      AppTheme.warmSand.withValues(alpha: 0.75),
                                  width: 2,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _statIcon(item['icon']?.toString()),
                                  color: AppTheme.warmSand,
                                  size: 20,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  item['value']?.toString() ?? '-',
                                  style: AppTheme.heading(
                                    size: 20,
                                    color: AppTheme.white,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item['label']?.toString() ?? '-',
                                  style: AppTheme.caption(
                                    size: 12.5,
                                    color: AppTheme.sageGreen
                                        .withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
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
    );
  }

  // ==================== 9. PEMERINTAHAN & LEMBAGA ====================
  Widget _buildGovernanceAndInstitutionsSection(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 920;

    if (_isLoadingData) {
      return const LoadingStatePanel(
        label: 'Memuat data aparatur & kelembagaan desa...',
      );
    }

    if (_dataError != null && _pemerintahan.isEmpty && _lembaga.isEmpty) {
      return ApiErrorPanel(
        message: _dataError!,
        onRetry: _loadHomepageCivicData,
      );
    }

    final pemerintahanColumn = ScrollReveal(
      distance: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            eyebrow: 'Tata Kelola Pemerintahan',
            title: 'Aparatur Desa',
            trailing: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                smoothPageRoute(const PemerintahanScreen()),
              ),
              icon: const Icon(Icons.account_tree_outlined, size: 16),
              label: const Text('Bagan Lengkap'),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _pemerintahan.take(4).length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _buildOfficialListRow(_pemerintahan[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final lembagaColumn = ScrollReveal(
      delay: const Duration(milliseconds: 110),
      distance: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            eyebrow: 'Partisipasi Masyarakat',
            title: 'Lembaga Kemasyarakatan',
            trailing: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                smoothPageRoute(const LembagaDesaScreen()),
              ),
              icon: const Icon(Icons.groups_2_outlined, size: 16),
              label: const Text('Semua Lembaga'),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _lembaga.take(4).length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _buildLembagaListRow(context, _lembaga[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          pemerintahanColumn,
          const SizedBox(height: 36),
          lembagaColumn,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: pemerintahanColumn),
        const SizedBox(width: 32),
        Expanded(child: lembagaColumn),
      ],
    );
  }

  Widget _buildOfficialListRow(Map<String, dynamic> official) {
    final isTop = official['level'] == 'top';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isTop ? AppTheme.forestGreen : AppTheme.sageGreen,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Icon(
              Icons.person_outline_rounded,
              size: 20,
              color: isTop ? AppTheme.warmSand : AppTheme.forestGreen,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  official['nama']?.toString() ?? '-',
                  style: AppTheme.cardTitle(
                    size: 15,
                    color: AppTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  official['jabatan']?.toString() ?? '-',
                  style: AppTheme.caption(
                    size: 12.8,
                    color: isTop ? AppTheme.warmSandDark : AppTheme.inkMuted,
                    weight: isTop ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (isTop)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.warmSandLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Text(
                'Kepala Desa',
                style: AppTheme.label(
                  size: 11,
                  color: AppTheme.warmSandDark,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLembagaListRow(BuildContext context, Map<String, dynamic> item) {
    final nama = item['nama']?.toString() ?? '-';
    final pimpinan = item['pimpinan']?.toString() ?? '-';
    final deskripsi = item['deskripsi']?.toString() ?? '';
    final pengurusRaw = item['pengurus'];
    final pengurus = pengurusRaw is List
        ? pengurusRaw
            .map((e) => Map<String, String>.from(
                  (e as Map)
                      .map((k, v) => MapEntry(k.toString(), v.toString())),
                ))
            .toList()
        : <Map<String, String>>[];

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          smoothPageRoute(
            LembagaDetailScreen(
              namaLembaga: nama,
              pimpinan: pimpinan,
              deskripsi: deskripsi,
              pengurus: pengurus,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.warmSandLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: const Icon(
                Icons.diversity_3_outlined,
                size: 20,
                color: AppTheme.warmSandDark,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nama,
                    style: AppTheme.cardTitle(
                      size: 14.8,
                      color: AppTheme.inkPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pimpinan: $pimpinan',
                    style:
                        AppTheme.caption(size: 12.5, color: AppTheme.inkMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppTheme.inkMuted,
            ),
          ],
        ),
      ),
    );
  }

  // ==================== 10. PETA LOKASI DESA ====================
  Widget _buildMapPreviewSection(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;
    const cibinuangCenter = LatLng(-6.9978426, 108.4732955);

    final batasMap = _profil?['batas_wilayah'] is Map
        ? Map<String, dynamic>.from(_profil!['batas_wilayah'] as Map)
        : <String, dynamic>{};

    final infoCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeading(
          eyebrow: 'Geospasial & Kewilayahan',
          title: 'Peta Lokasi Desa Cibinuang',
          subtitle:
              'Terletak strategis di Kecamatan Kuningan dengan akses langsung menuju pusat pelayanan publik Kabupaten Kuningan.',
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.white,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.sageBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Batas Administratif Wilayah',
                style: AppTheme.eyebrow(
                  size: 12,
                  color: AppTheme.forestGreen,
                ),
              ),
              const SizedBox(height: 12),
              _boundaryRow(
                'Utara',
                batasMap['utara']?.toString() ??
                    _profil?['batas_utara']?.toString() ??
                    'Kelurahan Kuningan',
              ),
              const SizedBox(height: 8),
              _boundaryRow(
                'Selatan',
                batasMap['selatan']?.toString() ??
                    _profil?['batas_selatan']?.toString() ??
                    'Desa Nangka',
              ),
              const SizedBox(height: 8),
              _boundaryRow(
                'Barat',
                batasMap['barat']?.toString() ??
                    _profil?['batas_barat']?.toString() ??
                    'Desa Windujanten',
              ),
              const SizedBox(height: 8),
              _boundaryRow(
                'Timur',
                batasMap['timur']?.toString() ??
                    _profil?['batas_timur']?.toString() ??
                    'Kelurahan Citangtu',
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          style: AppTheme.primaryButtonStyle(),
          onPressed: () =>
              Navigator.push(context, smoothPageRoute(const PetaDesaScreen())),
          icon: const Icon(Icons.open_in_full_rounded, size: 17),
          label: const Text('Buka Peta Interaktif Penuh'),
        ),
      ],
    );

    final mapPreview = Container(
      height: isDesktop ? 340 : 260,
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.sageBorder, width: 1.5),
        boxShadow: AppTheme.softShadow(),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Stack(
          children: [
            FlutterMap(
              options: const MapOptions(
                initialCenter: cibinuangCenter,
                initialZoom: 14.5,
                interactionOptions: InteractionOptions(
                  flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
                  userAgentPackageName:
                      'com.desacibinuang.desa_cibinuang_app',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: cibinuangCenter,
                      width: 190,
                      height: 84,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.forestGreen,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusSm),
                            ),
                            child: Text(
                              'Balai Desa Cibinuang',
                              style: AppTheme.label(
                                size: 11,
                                color: AppTheme.white,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.location_on_rounded,
                            color: AppTheme.statusDanger,
                            size: 32,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Text(
                  '-6.9978, 108.4733',
                  style: AppTheme.label(
                    size: 11,
                    color: AppTheme.forestGreen,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          infoCol,
          const SizedBox(height: 24),
          mapPreview,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 5, child: infoCol),
        const SizedBox(width: 36),
        Expanded(flex: 6, child: mapPreview),
      ],
    );
  }

  Widget _boundaryRow(String direction, String neighbor) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            direction,
            style: AppTheme.caption(
              size: 13,
              color: AppTheme.inkMuted,
              weight: FontWeight.w500,
            ),
          ),
        ),
        const Text(':  '),
        Expanded(
          child: Text(
            neighbor,
            style: AppTheme.body(
              size: 13.5,
              color: AppTheme.inkPrimary,
              weight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickServiceItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickServiceItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}
