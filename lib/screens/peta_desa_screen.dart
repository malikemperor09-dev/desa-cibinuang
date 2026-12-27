import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../widgets/app_scaffold.dart';

class PetaDesaScreen extends StatefulWidget {
  const PetaDesaScreen({super.key});

  @override
  State<PetaDesaScreen> createState() => _PetaDesaScreenState();
}

class _PetaDesaScreenState extends State<PetaDesaScreen> {
  // Variabel untuk jenis peta dan controller peta
  String _mapType = 'm';
  final MapController _mapController = MapController();
  double _currentZoom = 15.0;

  @override
  Widget build(BuildContext context) {
    final LatLng lokasiCibinuang = const LatLng(-6.9978426, 108.4732955);
    String urlTemplate = 'https://mt1.google.com/vt/lyrs=$_mapType&x={x}&y={y}&z={z}';

    return AppScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Judul
              const Center(
                child: Column(
                  children: [
                    Text(
                      'PETA & LOKASI DESA CIBINUANG',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Kecamatan Kuningan, Kabupaten Kuningan, Jawa Barat',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // WADAH PETA INTERAKTIF DENGAN KONTROL ZOOM & JENIS PETA
              Container(
                width: double.infinity,
                height: 420,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withOpacity(0.0), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.0),
                      blurRadius: 15,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      // PETA INTERAKTIF DENGAN INTERAKSI PENUH
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: lokasiCibinuang,
                          initialZoom: _currentZoom,
                          minZoom: 10.0,
                          maxZoom: 22.0,
                          // Mengizinkan interaksi rotasi dan pergerakan penuh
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
                            userAgentPackageName: 'com.example.desa_cibinuang_app',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: lokasiCibinuang,
                                width: 160,
                                height: 70,
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.black87.withOpacity(0.0),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.amber),
                                      ),
                                      child: const Text(
                                        'Kantor Desa Cibinuang',
                                        style: TextStyle(
                                          color: Colors.amber,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.location_on,
                                      color: Colors.redAccent,
                                      size: 36,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      // TOMBOL ZOOM-IN & ZOOM-OUT MANUAL (DI KIRI BAWAH PETA)
                      Positioned(
                        bottom: 16,
                        left: 16,
                        child: Column(
                          children: [
                            FloatingActionButton.small(
                              heroTag: 'zoom_in',
                              backgroundColor: Colors.black87.withOpacity(0.0),
                              foregroundColor: Colors.amber,
                              onPressed: () {
                                setState(() {
                                  _currentZoom = (_currentZoom + 1).clamp(10.0, 22.0);
                                  _mapController.move(lokasiCibinuang, _currentZoom);
                                });
                              },
                              child: const Icon(Icons.add),
                            ),
                            const SizedBox(height: 8),
                            FloatingActionButton.small(
                              heroTag: 'zoom_out',
                              backgroundColor: Colors.black87.withOpacity(0.0),
                              foregroundColor: Colors.amber,
                              onPressed: () {
                                setState(() {
                                  _currentZoom = (_currentZoom - 1).clamp(10.0, 22.0);
                                  _mapController.move(lokasiCibinuang, _currentZoom);
                                });
                              },
                              child: const Icon(Icons.remove),
                            ),
                          ],
                        ),
                      ),

                      // TOMBOL PEMILIH JENIS PETA (POJOK KANAN ATAS)
                      Positioned(
                        top: 14,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black87.withOpacity(0.0),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.amber, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMapTypeButton('Standar', 'm'),
                              const SizedBox(width: 4),
                              _buildMapTypeButton('Satelit', 's'),
                              const SizedBox(width: 4),
                              _buildMapTypeButton('Medan', 'p'),
                            ],
                          ),
                        ),
                      ),

                      // BADGE INDIKATOR MAPS REALTIME (POJOK KIRI ATAS)
                      Positioned(
                        top: 14,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black87.withOpacity(0.0),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.amber.shade300, width: 1),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.map, color: Colors.amber, size: 14),
                              SizedBox(width: 6),
                              Text(
                                'Google Maps Live 2026',
                                style: TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // INFORMASI BATAS WILAYAH & TOMBOL PETUNJUK ARAH GPS
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Batas Wilayah Desa Cibinuang (Data Peta Digital):',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '• Sebelah Utara : Kelurahan Kuningan\n'
                      '• Sebelah Selatan : Desa Nangka\n'
                      '• Sebelah Barat : Desa Windujanten\n'
                      '• Sebelah Timur : Kelurahan Citangtu',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.5),
                    ),
                    const Divider(height: 24, color: Colors.white24),
                    Center(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Membuka rute petunjuk arah Google Maps GPS...'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.directions, size: 18),
                        label: const Text(
                          'Buka Petunjuk Arah (Google Maps / GPS)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
    );
  }

  // Widget Bantuan Tombol Pemilih Jenis Peta
  Widget _buildMapTypeButton(String label, String typeKey) {
    bool isSelected = _mapType == typeKey;
    return InkWell(
      onTap: () {
        setState(() {
          _mapType = typeKey;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? Colors.amber : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.amberAccent,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}