import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/scroll_motion.dart';

class PetaDesaScreen extends StatefulWidget {
  const PetaDesaScreen({super.key});

  @override
  State<PetaDesaScreen> createState() => _PetaDesaScreenState();
}

class _PetaDesaScreenState extends State<PetaDesaScreen> {
  String _mapType = 'm';
  final MapController _mapController = MapController();
  double _currentZoom = 15.0;
  Map<String, dynamic>? _profil;

  static const LatLng _defaultLokasi = LatLng(-6.9978426, 108.4732955);

  @override
  void initState() {
    super.initState();
    _loadProfilBoundaries();
  }

  Future<void> _loadProfilBoundaries() async {
    try {
      final data = await ApiService.fetchProfil();
      if (!mounted) return;
      setState(() => _profil = data);
    } catch (_) {
      // Tetap gunakan koordinat & batas resmi Desa Cibinuang bila offline
    }
  }

  LatLng get _lokasiCibinuang {
    final lat = (_profil?['latitude'] as num?)?.toDouble();
    final lng = (_profil?['longitude'] as num?)?.toDouble();
    if (lat != null && lng != null) {
      return LatLng(lat, lng);
    }
    return _defaultLokasi;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 920;
    final centerPoint = _lokasiCibinuang;
    final urlTemplate =
        'https://mt1.google.com/vt/lyrs=$_mapType&x={x}&y={y}&z={z}';

    final mapViewport = Container(
      width: double.infinity,
      height: isDesktop ? 490 : 380,
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.borderSubtle, width: 1.5),
        boxShadow: AppTheme.softShadow(),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: centerPoint,
                initialZoom: _currentZoom,
                minZoom: 10.0,
                maxZoom: 22.0,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all,
                ),
                onPositionChanged: (position, hasGesture) {
                  if (position.zoom != null) {
                    _currentZoom = position.zoom!;
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: urlTemplate,
                  userAgentPackageName:
                      'com.desacibinuang.desa_cibinuang_app',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: centerPoint,
                      width: 196,
                      height: 86,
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
                              boxShadow: AppTheme.softShadow(opacity: 0.2),
                            ),
                            child: Text(
                              'Kantor Desa Cibinuang',
                              style: AppTheme.label(
                                size: 10.5,
                                color: AppTheme.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.location_on_rounded,
                            color: AppTheme.statusDanger,
                            size: 34,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Pemilih Lapisan Peta (Pojok Kanan Atas)
            Positioned(
              top: 14,
              right: 14,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.borderSubtle),
                  boxShadow: AppTheme.softShadow(opacity: 0.12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMapTypeButton('Peta Jalan', 'm'),
                    const SizedBox(width: 4),
                    _buildMapTypeButton('Satelit', 's'),
                    const SizedBox(width: 4),
                    _buildMapTypeButton('Topografi', 'p'),
                  ],
                ),
              ),
            ),

            // Kontrol Zoom & Pusatkan Balai Desa (Pojok Kiri Bawah)
            Positioned(
              bottom: 16,
              left: 16,
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.borderSubtle),
                  boxShadow: AppTheme.softShadow(opacity: 0.12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Perbesar Peta',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add_rounded,
                          color: AppTheme.forestGreen),
                      onPressed: () {
                        setState(() {
                          _currentZoom =
                              (_currentZoom + 1).clamp(10.0, 22.0);
                          _mapController.move(centerPoint, _currentZoom);
                        });
                      },
                    ),
                    const Divider(height: 1),
                    IconButton(
                      tooltip: 'Perkecil Peta',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove_rounded,
                          color: AppTheme.forestGreen),
                      onPressed: () {
                        setState(() {
                          _currentZoom =
                              (_currentZoom - 1).clamp(10.0, 22.0);
                          _mapController.move(centerPoint, _currentZoom);
                        });
                      },
                    ),
                    const Divider(height: 1),
                    IconButton(
                      tooltip: 'Pusatkan ke Balai Desa',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.my_location_rounded,
                          color: AppTheme.warmSandDark, size: 19),
                      onPressed: () {
                        setState(() {
                          _currentZoom = 15.5;
                          _mapController.move(centerPoint, _currentZoom);
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final territoryPanel = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Geospasial Wilayah',
            style: AppTheme.eyebrow(
              size: 12,
              color: AppTheme.warmSandDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Batas Wilayah Desa Cibinuang',
            style: AppTheme.heading(size: 19, color: AppTheme.forestGreen),
          ),
          const SizedBox(height: 6),
          Text(
            'Kecamatan Kuningan, Kabupaten Kuningan, Provinsi Jawa Barat',
            style: AppTheme.body(size: 13, color: AppTheme.inkSecondary),
          ),
          const SizedBox(height: 18),
          _compassItem(
            'Sebelah Utara',
            _profil?['batas_utara']?.toString() ?? 'Kelurahan Kuningan',
            Icons.north_rounded,
          ),
          const Divider(height: 20),
          _compassItem(
            'Sebelah Selatan',
            _profil?['batas_selatan']?.toString() ?? 'Desa Nangka',
            Icons.south_rounded,
          ),
          const Divider(height: 20),
          _compassItem(
            'Sebelah Barat',
            _profil?['batas_barat']?.toString() ?? 'Desa Windujanten',
            Icons.west_rounded,
          ),
          const Divider(height: 20),
          _compassItem(
            'Sebelah Timur',
            _profil?['batas_timur']?.toString() ?? 'Kelurahan Citangtu',
            Icons.east_rounded,
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.sageGreen,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Titik Koordinat Balai Desa',
                  style: AppTheme.label(
                    size: 11,
                    color: AppTheme.forestGreen,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 3),
                SelectableText(
                  '${centerPoint.latitude.toStringAsFixed(7)}, ${centerPoint.longitude.toStringAsFixed(7)}',
                  style: AppTheme.heading(
                    size: 14.5,
                    color: AppTheme.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: AppTheme.primaryButtonStyle(),
              onPressed: () {
                _mapController.move(centerPoint, 16.5);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Peta dipusatkan ke Kantor Desa Cibinuang (${centerPoint.latitude.toStringAsFixed(5)}, ${centerPoint.longitude.toStringAsFixed(5)}).',
                    ),
                    backgroundColor: AppTheme.forestGreen,
                  ),
                );
              },
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Fokuskan Lokasi Balai Desa'),
            ),
          ),
        ],
      ),
    );

    return AppScaffold(
      currentRouteKey: 'peta',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeaderBanner(
            category: 'Peta Digital & Batas Wilayah',
            title: 'Peta & Lokasi Desa Cibinuang',
            subtitle:
                'Jelajahi peta jalan, citra satelit, dan topografi wilayah Desa Cibinuang beserta titik koordinat resmi Kantor Kepala Desa.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 7,
                          child: ScrollReveal(distance: 18, child: mapViewport),
                        ),
                        const SizedBox(width: 28),
                        Expanded(
                          flex: 4,
                          child: ScrollReveal(
                            delay: const Duration(milliseconds: 100),
                            distance: 18,
                            child: territoryPanel,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        ScrollReveal(distance: 18, child: mapViewport),
                        const SizedBox(height: 24),
                        ScrollReveal(distance: 18, child: territoryPanel),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _compassItem(String direction, String area, IconData icon) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppTheme.cream,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Icon(icon, size: 17, color: AppTheme.forestGreen),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                direction,
                style: AppTheme.body(size: 12, color: AppTheme.inkMuted),
              ),
              Text(
                area,
                style: AppTheme.heading(size: 14.5, color: AppTheme.inkPrimary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapTypeButton(String label, String typeKey) {
    final isSelected = _mapType == typeKey;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () => setState(() => _mapType = typeKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.forestGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        ),
        child: Text(
          label,
          style: AppTheme.label(
            size: 11.5,
            color: isSelected ? AppTheme.white : AppTheme.inkPrimary,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}
