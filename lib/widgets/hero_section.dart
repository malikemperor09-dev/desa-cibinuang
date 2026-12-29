import 'package:flutter/material.dart';
import '../screens/layanan_screen.dart';
import '../screens/portal_warga_screen.dart';
import '../screens/profil_desa_screen.dart';
import '../services/weather_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/desa_image.dart';
import '../widgets/page_transitions.dart';
import '../widgets/scroll_motion.dart';
import '../widgets/weather_widgets.dart';

class HeroSection extends StatefulWidget {
  const HeroSection({super.key});

  @override
  State<HeroSection> createState() => _HeroSectionState();
}

class _HeroSectionState extends State<HeroSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _plaqueFade;
  late final Animation<Offset> _plaqueSlide;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    _titleFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(_titleFade);

    _plaqueFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
    );
    _plaqueSlide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(_plaqueFade);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      GalleryPhotoCache.instance.ensureLoaded();
      if (PageScrollScope.prefersReducedMotion(context)) {
        _entranceController.value = 1.0;
      } else {
        _entranceController.forward();
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 980;
    final isMobile = width < 640;
    final reduceMotion = PageScrollScope.prefersReducedMotion(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        WeatherService.instance,
        GalleryPhotoCache.instance,
      ]),
      builder: (context, _) {
        final weather = WeatherService.instance.data;
        final mood = WeatherVisualMood.fromWeather(weather);
        final dynamicHeroUrl = GalleryPhotoCache.instance.resolvePlacementUrl(
          'hero',
          AppTheme.heroVillagePhotoUrl,
        );

        final copyWidget = _buildHeroCopy(
          context,
          isMobile: isMobile,
          mood: mood,
          weather: weather,
        );
        final plaqueWidget = _buildCivicInfoPlaque(context, weather);

        return Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppTheme.deepForest,
            border: Border(
              bottom: BorderSide(color: AppTheme.warmSand, width: 2.5),
            ),
          ),
          child: ClipRect(
            child: Stack(
              children: [
                // 1. Foto Lanskap Kehidupan Desa Agraris dengan Parallax vertikal lembut (dikelola Admin)
                Positioned.fill(
                  top: -36,
                  bottom: -36,
                  child: ParallaxLayer(
                    speed: 0.20,
                    maxShift: 34,
                    child: DesaImage(
                      imageUrl: dynamicHeroUrl,
                      fit: BoxFit.cover,
                      cacheWidth: 1600,
                    ),
                  ),
                ),

                // 2. Scrim penyesuaian cuaca & kontras keterbacaan teks
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          mood.heroOverlayStart,
                          mood.heroOverlayEnd,
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Elemen dekoratif garis horizon halus dengan parallax ringan
                Positioned(
                  right: -60,
                  bottom: -80,
                  child: IgnorePointer(
                    child: ParallaxLayer(
                      speed: -0.12,
                      maxShift: 26,
                      child: Container(
                        width: 280,
                        height: 280,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.warmSand.withValues(alpha: 0.12),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Animasi atmosfer cuaca dinamis (HANYA di area Hero)
                Positioned.fill(
                  child: HeroWeatherAtmosphere(weather: weather),
                ),

                // 5. Konten Utama Hero Section dengan animasi masuk halus
                ContentContainer(
                  padding: EdgeInsets.symmetric(
                    horizontal: width >= 1024 ? 36 : (width >= 640 ? 24 : 16),
                    vertical: isDesktop ? 74 : (isMobile ? 42 : 56),
                  ),
                  child: isDesktop
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              flex: 7,
                              child: reduceMotion
                                  ? copyWidget
                                  : FadeTransition(
                                      opacity: _titleFade,
                                      child: SlideTransition(
                                        position: _titleSlide,
                                        child: copyWidget,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 44),
                            Expanded(
                              flex: 4,
                              child: reduceMotion
                                  ? plaqueWidget
                                  : FadeTransition(
                                      opacity: _plaqueFade,
                                      child: SlideTransition(
                                        position: _plaqueSlide,
                                        child: plaqueWidget,
                                      ),
                                    ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            reduceMotion
                                ? copyWidget
                                : FadeTransition(
                                    opacity: _titleFade,
                                    child: SlideTransition(
                                      position: _titleSlide,
                                      child: copyWidget,
                                    ),
                                  ),
                            const SizedBox(height: 28),
                            reduceMotion
                                ? plaqueWidget
                                : FadeTransition(
                                    opacity: _plaqueFade,
                                    child: SlideTransition(
                                      position: _plaqueSlide,
                                      child: plaqueWidget,
                                    ),
                                  ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroCopy(
    BuildContext context, {
    required bool isMobile,
    required WeatherVisualMood mood,
    required VillageWeatherData? weather,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: mood.accentBadgeBg,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Text(
                'Pemerintah Desa Cibinuang • Kab. Kuningan',
                style: AppTheme.label(
                  size: 11.5,
                  color: mood.accentBadgeFg,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            if (weather != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.deepForest.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(
                    color: AppTheme.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      weather.isNight
                          ? Icons.nights_stay_outlined
                          : Icons.wb_sunny_outlined,
                      size: 13,
                      color: AppTheme.warmSand,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${weather.conditionLabel} • ${weather.temperatureC.toStringAsFixed(1)}°C',
                      style: AppTheme.caption(
                        size: 12,
                        color: AppTheme.white,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(
            'Desa mandiri, asri, dan terbuka dalam pelayanan masyarakat',
            style: AppTheme.displayTitle(
              isMobile: isMobile,
              color: AppTheme.white,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Text(
            'Pusat informasi resmi, pengajuan surat administrasi warga, potensi ekonomi UMKM lokal, serta transparansi pemerintahan Desa Cibinuang, Kecamatan Kuningan.',
            style: AppTheme.lead(
              isMobile: isMobile,
              color: AppTheme.cream.withValues(alpha: 0.92),
            ),
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            ElevatedButton.icon(
              style: AppTheme.warmSandButtonStyle(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  smoothPageRoute(const LayananScreen()),
                );
              },
              icon: const Icon(Icons.description_outlined, size: 18),
              label: const Text('Ajukan Surat Online'),
            ),
            OutlinedButton.icon(
              style: AppTheme.secondaryOutlineStyle(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                borderColor: AppTheme.white.withValues(alpha: 0.75),
                foregroundColor: AppTheme.white,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  smoothPageRoute(const PortalWargaScreen()),
                );
              },
              icon: const Icon(Icons.track_changes_rounded, size: 18),
              label: const Text('Portal & Pengaduan Warga'),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.warmSand,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                textStyle: AppTheme.label(size: 13.5),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  smoothPageRoute(const ProfilDesaScreen()),
                );
              },
              icon: const Icon(Icons.explore_outlined, size: 18),
              label: const Text('Kenali Profil Desa'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCivicInfoPlaque(
    BuildContext context,
    VillageWeatherData? weather,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: AppTheme.softShadow(opacity: 0.14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 4,
              color: AppTheme.warmSand,
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Informasi Pelayanan Balai Desa',
                    style: AppTheme.eyebrow(
                      size: 12,
                      color: AppTheme.warmSandDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Kantor Kepala Desa Cibinuang',
                    style: AppTheme.cardTitle(
                      size: 18,
                      color: AppTheme.forestGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat',
                    style: AppTheme.caption(
                      size: 13,
                      color: AppTheme.inkSecondary,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1),
                  ),
                  _plaqueRow(
                    Icons.access_time_rounded,
                    'Jam pelayanan loket',
                    'Senin – Jumat, 08.00 – 15.30 WIB',
                  ),
                  const SizedBox(height: 10),
                  _plaqueRow(
                    Icons.bolt_outlined,
                    'Layanan mandiri online',
                    'Tersedia 24 jam dengan kode lacak surat',
                  ),
                  const SizedBox(height: 10),
                  _plaqueRow(
                    Icons.call_outlined,
                    'Kontak resmi pemdes',
                    '(0232) 123456 • pemdes@cibinuang.desa.id',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _plaqueRow(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppTheme.sageGreen,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          child: Icon(icon, size: 15, color: AppTheme.forestGreen),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.caption(
                  size: 11.8,
                  color: AppTheme.inkMuted,
                ),
              ),
              Text(
                value,
                style: AppTheme.body(
                  size: 13,
                  color: AppTheme.inkPrimary,
                  weight: FontWeight.w500,
                  height: 1.38,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
