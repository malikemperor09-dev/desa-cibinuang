import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../theme/app_theme.dart';

/// Palet suasana visual dinamis berdasarkan data cuaca aktual Open-Meteo.
class WeatherVisualMood {
  final Color heroOverlayStart;
  final Color heroOverlayEnd;
  final Color surfaceTint;
  final Color accentBadgeBg;
  final Color accentBadgeFg;
  final String moodCaption;

  const WeatherVisualMood({
    required this.heroOverlayStart,
    required this.heroOverlayEnd,
    required this.surfaceTint,
    required this.accentBadgeBg,
    required this.accentBadgeFg,
    required this.moodCaption,
  });

  static WeatherVisualMood fromWeather(VillageWeatherData? weather) {
    if (weather == null) {
      // Fallback netral ketika API belum tersedia
      return WeatherVisualMood(
        heroOverlayStart: AppTheme.deepForest.withValues(alpha: 0.78),
        heroOverlayEnd: AppTheme.forestGreen.withValues(alpha: 0.56),
        surfaceTint: AppTheme.cream,
        accentBadgeBg: AppTheme.warmSand,
        accentBadgeFg: AppTheme.deepForest,
        moodCaption: 'Suasana Desa Cibinuang',
      );
    }

    if (weather.isNight) {
      final isRainyNight =
          weather.condition == VillageWeatherCondition.rain ||
          weather.condition == VillageWeatherCondition.heavyRain;
      return WeatherVisualMood(
        heroOverlayStart: const Color(0xFF08171B).withValues(alpha: 0.88),
        heroOverlayEnd: const Color(0xFF102A2E).withValues(alpha: 0.74),
        surfaceTint: const Color(0xFFF2F4F1),
        accentBadgeBg: const Color(0xFFD9B982),
        accentBadgeFg: const Color(0xFF0A1D19),
        moodCaption: isRainyNight
            ? 'Malam Hujan di Desa Cibinuang'
            : 'Suasana Malam Desa Cibinuang',
      );
    }

    switch (weather.condition) {
      case VillageWeatherCondition.heavyRain:
        return WeatherVisualMood(
          heroOverlayStart: const Color(0xFF132A2E).withValues(alpha: 0.86),
          heroOverlayEnd: const Color(0xFF1E3E42).withValues(alpha: 0.70),
          surfaceTint: const Color(0xFFF1F4F2),
          accentBadgeBg: const Color(0xFFD7E6EA),
          accentBadgeFg: const Color(0xFF112A2E),
          moodCaption: 'Hujan Lebat • Waspada Genangan & Jalan Licin',
        );
      case VillageWeatherCondition.rain:
        return WeatherVisualMood(
          heroOverlayStart: const Color(0xFF153234).withValues(alpha: 0.82),
          heroOverlayEnd: const Color(0xFF214847).withValues(alpha: 0.64),
          surfaceTint: const Color(0xFFF3F6F3),
          accentBadgeBg: const Color(0xFFE0ECEC),
          accentBadgeFg: const Color(0xFF143534),
          moodCaption: 'Suasana Hujan Sejuk di Cibinuang',
        );
      case VillageWeatherCondition.cloudy:
        return WeatherVisualMood(
          heroOverlayStart: const Color(0xFF1A3A33).withValues(alpha: 0.80),
          heroOverlayEnd: const Color(0xFF2B4E45).withValues(alpha: 0.60),
          surfaceTint: const Color(0xFFF5F6F1),
          accentBadgeBg: AppTheme.sageGreen,
          accentBadgeFg: AppTheme.forestGreen,
          moodCaption: 'Langit Teduh Berawan di Desa Cibinuang',
        );
      case VillageWeatherCondition.clear:
        return WeatherVisualMood(
          heroOverlayStart: AppTheme.deepForest.withValues(alpha: 0.70),
          heroOverlayEnd: AppTheme.forestGreen.withValues(alpha: 0.42),
          surfaceTint: AppTheme.cream,
          accentBadgeBg: AppTheme.warmSand,
          accentBadgeFg: AppTheme.deepForest,
          moodCaption: 'Cuaca Cerah & Bersahabat di Cibinuang',
        );
    }
  }
}

/// Lapisan animasi cuaca yang HANYA dirender di dalam area Hero Section.
///
/// - Cerah siang: tanpa animasi hujan, pencahayaan terang natural.
/// - Berawan: siluet kabut/awan tipis bergerak perlahan horizontal.
/// - Hujan: tetesan hujan jatuh halus dari atas ke bawah.
/// - Hujan lebat: intensitas tetesan hujan lebih rapat & cepat dengan performa ringan.
/// - Malam cerah/berawan: pendar bintang redup tenang tanpa mengganggu teks.
class HeroWeatherAtmosphere extends StatefulWidget {
  final VillageWeatherData? weather;

  const HeroWeatherAtmosphere({super.key, required this.weather});

  @override
  State<HeroWeatherAtmosphere> createState() => _HeroWeatherAtmosphereState();
}

class _HeroWeatherAtmosphereState extends State<HeroWeatherAtmosphere>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_RainDropSeed> _rainSeeds;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    _rainSeeds = List.generate(
      85,
      (_) => _RainDropSeed(
        xFactor: rng.nextDouble(),
        yOffset: rng.nextDouble(),
        speedFactor: 0.65 + rng.nextDouble() * 0.75,
        length: 12.0 + rng.nextDouble() * 14.0,
        opacity: 0.16 + rng.nextDouble() * 0.24,
      ),
    );
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant HeroWeatherAtmosphere oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weather?.weatherCode != widget.weather?.weatherCode ||
        oldWidget.weather?.isDay != widget.weather?.isDay) {
      _syncAnimationState();
    }
  }

  void _syncAnimationState() {
    final w = widget.weather;
    final needsMotion = w != null &&
        (w.condition == VillageWeatherCondition.cloudy ||
            w.condition == VillageWeatherCondition.rain ||
            w.condition == VillageWeatherCondition.heavyRain);

    if (needsMotion) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.weather;
    if (w == null) return const SizedBox.shrink();

    // Ketika cerah siang: tampilan normal, tidak ada animasi hujan/partikel
    if (w.condition == VillageWeatherCondition.clear && !w.isNight) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _HeroWeatherPainter(
                progress: _controller.value,
                condition: w.condition,
                isNight: w.isNight,
                seeds: _rainSeeds,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _RainDropSeed {
  final double xFactor;
  final double yOffset;
  final double speedFactor;
  final double length;
  final double opacity;

  const _RainDropSeed({
    required this.xFactor,
    required this.yOffset,
    required this.speedFactor,
    required this.length,
    required this.opacity,
  });
}

class _HeroWeatherPainter extends CustomPainter {
  final double progress;
  final VillageWeatherCondition condition;
  final bool isNight;
  final List<_RainDropSeed> seeds;

  const _HeroWeatherPainter({
    required this.progress,
    required this.condition,
    required this.isNight,
    required this.seeds,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Nuansa bintang lembut saat malam cerah/berawan
    if (isNight &&
        condition != VillageWeatherCondition.rain &&
        condition != VillageWeatherCondition.heavyRain) {
      final starPaint = Paint()..style = PaintingStyle.fill;
      for (int i = 0; i < 22; i++) {
        final seed = seeds[i];
        final sx = seed.xFactor * size.width;
        final sy = (seed.yOffset * 0.55) * size.height;
        starPaint.color = Colors.white.withValues(alpha: 0.14 + (i % 3) * 0.08);
        canvas.drawCircle(Offset(sx, sy), (i % 2 == 0) ? 1.3 : 0.9, starPaint);
      }
    }

    // 2. Awan / kabut tipis bergerak perlahan ketika berawan (atau mendung hujan)
    if (condition == VillageWeatherCondition.cloudy ||
        condition == VillageWeatherCondition.rain ||
        condition == VillageWeatherCondition.heavyRain) {
      final cloudOpacity =
          condition == VillageWeatherCondition.cloudy ? 0.10 : 0.07;
      final cloudPaint = Paint()
        ..color = Colors.white.withValues(alpha: cloudOpacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);

      final drift1 = ((progress * size.width * 0.55) % (size.width + 320)) - 160;
      final drift2 =
          (((progress + 0.48) * size.width * 0.40) % (size.width + 360)) - 180;

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(drift1, size.height * 0.22),
          width: 320,
          height: 84,
        ),
        cloudPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width - drift2, size.height * 0.36),
          width: 380,
          height: 96,
        ),
        cloudPaint,
      );
    }

    // 3. Tetesan hujan bergerak dari atas ke bawah (khusus kondisi hujan / hujan lebat)
    if (condition == VillageWeatherCondition.rain ||
        condition == VillageWeatherCondition.heavyRain) {
      final isHeavy = condition == VillageWeatherCondition.heavyRain;
      final dropCount = isHeavy ? seeds.length : 42;
      final cycleSpeed = isHeavy ? 11.0 : 6.5;
      final slantX = isHeavy ? -5.5 : -2.5;

      final rainPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = isHeavy ? 1.35 : 1.05;

      for (int i = 0; i < dropCount; i++) {
        final s = seeds[i];
        final travel =
            (s.yOffset + progress * cycleSpeed * s.speedFactor) % 1.0;
        final x = (s.xFactor * size.width) + (travel * slantX * 3);
        final y = travel * (size.height + 30) - 20;
        final len = isHeavy ? s.length * 1.3 : s.length;

        rainPaint.color = const Color(0xFFDCEEF5).withValues(
          alpha: isHeavy ? (s.opacity * 1.25).clamp(0.15, 0.48) : s.opacity,
        );

        canvas.drawLine(
          Offset(x, y),
          Offset(x + slantX, y + len),
          rainPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeroWeatherPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.condition != condition ||
        oldDelegate.isNight != isNight;
  }
}

/// Seksi Informasi Cuaca Aktual Desa Cibinuang (digunakan di Beranda).
///
/// Menampilkan temperatur, kondisi cuaca, kelembapan, kecepatan angin,
/// peluang/intensitas hujan, waktu pembaruan data, serta state loading/error/fallback.
class VillageWeatherSection extends StatelessWidget {
  final WeatherController controller;

  const VillageWeatherSection({
    super.key,
    required this.controller,
  });

  IconData _weatherIcon(VillageWeatherData data) {
    if (data.condition == VillageWeatherCondition.heavyRain) {
      return Icons.thunderstorm_outlined;
    }
    if (data.condition == VillageWeatherCondition.rain) {
      return Icons.grain_rounded;
    }
    if (data.condition == VillageWeatherCondition.cloudy) {
      return data.isNight ? Icons.nights_stay_outlined : Icons.cloud_outlined;
    }
    return data.isNight ? Icons.dark_mode_outlined : Icons.wb_sunny_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final width = MediaQuery.of(context).size.width;
        final isMobile = width < 760;
        final weather = controller.data;
        final isLoading = controller.isLoading && weather == null;
        final error = controller.errorMessage;

        final bool isNightCard = weather?.isNight ?? false;
        final bool isRainyCard =
            weather?.condition == VillageWeatherCondition.rain ||
            weather?.condition == VillageWeatherCondition.heavyRain;

        final Color panelBg = isNightCard
            ? const Color(0xFF102624)
            : (isRainyCard ? const Color(0xFF183A3B) : AppTheme.sageGreen);
        final Color primaryText =
            (isNightCard || isRainyCard) ? AppTheme.white : AppTheme.forestGreen;
        final Color secondaryText = (isNightCard || isRainyCard)
            ? AppTheme.sageGreen.withValues(alpha: 0.82)
            : AppTheme.inkSecondary;
        final Color metricBg = (isNightCard || isRainyCard)
            ? AppTheme.white.withValues(alpha: 0.08)
            : AppTheme.white;
        final Color metricBorder = (isNightCard || isRainyCard)
            ? AppTheme.white.withValues(alpha: 0.14)
            : AppTheme.sageBorder;

        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 20 : 28),
          decoration: BoxDecoration(
            color: panelBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            border: Border.all(
              color: (isNightCard || isRainyCard)
                  ? AppTheme.warmSand.withValues(alpha: 0.35)
                  : AppTheme.sageBorder,
            ),
          ),
          child: isLoading
              ? _buildLoadingState(primaryText, secondaryText)
              : (weather == null
                  ? _buildFallbackErrorState(error)
                  : _buildWeatherContent(
                      context,
                      weather: weather,
                      isMobile: isMobile,
                      isDarkPanel: isNightCard || isRainyCard,
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                      metricBg: metricBg,
                      metricBorder: metricBorder,
                    )),
        );
      },
    );
  }

  Widget _buildLoadingState(Color primaryText, Color secondaryText) {
    return Row(
      children: [
        const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: AppTheme.forestGreen,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Memuat Cuaca Aktual Desa Cibinuang...',
                style: AppTheme.heading(size: 15.5, color: primaryText),
              ),
              const SizedBox(height: 2),
              Text(
                'Menghubungkan ke stasiun pengamatan Open-Meteo (Kec. Kuningan, Jawa Barat)',
                style: AppTheme.body(size: 12.5, color: secondaryText),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackErrorState(String? errorMsg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.white,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                border: Border.all(color: AppTheme.sageBorder),
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: AppTheme.forestGreen,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Informasi Cuaca Aktual Desa Cibinuang',
                    style: AppTheme.heading(size: 16, color: AppTheme.forestGreen),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    errorMsg ??
                        'Layanan cuaca Open-Meteo sedang tidak terjangkau. Data cuaca tidak ditampilkan hingga koneksi pulih.',
                    style: AppTheme.body(size: 13, color: AppTheme.inkSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          style: AppTheme.secondaryOutlineStyle(),
          onPressed: controller.refresh,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Muat Ulang Cuaca'),
        ),
      ],
    );
  }

  Widget _buildWeatherContent(
    BuildContext context, {
    required VillageWeatherData weather,
    required bool isMobile,
    required bool isDarkPanel,
    required Color primaryText,
    required Color secondaryText,
    required Color metricBg,
    required Color metricBorder,
  }) {
    final rainMetricLabel = weather.precipitationProbabilityPercent != null
        ? 'Peluang Hujan'
        : 'Curah Hujan';
    final rainMetricValue = weather.precipitationProbabilityPercent != null
        ? '${weather.precipitationProbabilityPercent}% (${weather.precipitationMm.toStringAsFixed(1)} mm)'
        : '${weather.precipitationMm.toStringAsFixed(1)} mm';

    final leftOverview = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isDarkPanel
                    ? AppTheme.warmSand.withValues(alpha: 0.2)
                    : AppTheme.forestGreen,
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              ),
              child: Text(
                'Cuaca Aktual Desa Cibinuang',
                style: AppTheme.label(
                  size: 11.5,
                  color: isDarkPanel ? AppTheme.warmSand : AppTheme.white,
                ),
              ),
            ),
            Text(
              'Kec. Kuningan • Open-Meteo Live',
              style: AppTheme.body(size: 12, color: secondaryText),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isDarkPanel
                    ? AppTheme.warmSand.withValues(alpha: 0.16)
                    : AppTheme.white,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                border: Border.all(color: metricBorder),
              ),
              child: Icon(
                _weatherIcon(weather),
                size: 30,
                color: isDarkPanel ? AppTheme.warmSand : AppTheme.forestGreen,
              ),
            ),
            const SizedBox(width: 16),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${weather.temperatureC.toStringAsFixed(1)}°C',
                        style: AppTheme.heading(
                          size: isMobile ? 30 : 34,
                          color: primaryText,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    weather.conditionLabel,
                    style: AppTheme.heading(
                      size: 16,
                      color: isDarkPanel ? AppTheme.warmSand : AppTheme.pineMuted,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.schedule_rounded, size: 14, color: secondaryText),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Pembaruan data: ${weather.updatedTimeLabel}',
                style: AppTheme.body(size: 12, color: secondaryText),
              ),
            ),
            IconButton(
              onPressed: controller.isLoading ? null : controller.refresh,
              tooltip: 'Perbarui data cuaca',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.refresh_rounded,
                size: 18,
                color: isDarkPanel ? AppTheme.warmSand : AppTheme.forestGreen,
              ),
            ),
          ],
        ),
      ],
    );

    final metricsGrid = LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth < 520;
        final itemWidth = twoCols
            ? (constraints.maxWidth - 12) / 2
            : (constraints.maxWidth - 24) / 3;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildMetricTile(
              width: itemWidth,
              icon: Icons.water_drop_outlined,
              label: 'Kelembapan Udara',
              value: '${weather.humidityPercent}%',
              bg: metricBg,
              border: metricBorder,
              primaryText: primaryText,
              secondaryText: secondaryText,
              isDarkPanel: isDarkPanel,
            ),
            _buildMetricTile(
              width: itemWidth,
              icon: Icons.air_rounded,
              label: 'Kecepatan Angin',
              value: '${weather.windSpeedKmh.toStringAsFixed(1)} km/j',
              bg: metricBg,
              border: metricBorder,
              primaryText: primaryText,
              secondaryText: secondaryText,
              isDarkPanel: isDarkPanel,
            ),
            _buildMetricTile(
              width: twoCols ? constraints.maxWidth : itemWidth,
              icon: Icons.umbrella_outlined,
              label: rainMetricLabel,
              value: rainMetricValue,
              bg: metricBg,
              border: metricBorder,
              primaryText: primaryText,
              secondaryText: secondaryText,
              isDarkPanel: isDarkPanel,
            ),
          ],
        );
      },
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leftOverview,
          const SizedBox(height: 16),
          metricsGrid,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 5, child: leftOverview),
        const SizedBox(width: 24),
        Expanded(flex: 7, child: metricsGrid),
      ],
    );
  }

  Widget _buildMetricTile({
    required double width,
    required IconData icon,
    required String label,
    required String value,
    required Color bg,
    required Color border,
    required Color primaryText,
    required Color secondaryText,
    required bool isDarkPanel,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 19,
            color: isDarkPanel ? AppTheme.warmSand : AppTheme.forestGreen,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: AppTheme.heading(
              size: 16.5,
              color: primaryText,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTheme.body(size: 12, color: secondaryText),
          ),
        ],
      ),
    );
  }
}
