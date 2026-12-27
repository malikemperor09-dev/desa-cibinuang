import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';
import 'lembaga_detail_screen.dart';

class LembagaDesaScreen extends StatefulWidget {
  const LembagaDesaScreen({super.key});

  @override
  State<LembagaDesaScreen> createState() => _LembagaDesaScreenState();
}

class _LembagaDesaScreenState extends State<LembagaDesaScreen> {
  List<Map<String, dynamic>> _lembagaList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLembaga();
  }

  Future<void> _loadLembaga() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchLembaga();
      if (!mounted) return;
      setState(() {
        _lembagaList = data;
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

  @override
  Widget build(BuildContext context) {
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
                      'LEMBAGA DESA CIBINUANG',
                      style: TextStyle(
                        color: Colors.amber,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Daftar lembaga kemasyarakatan resmi yang aktif di Desa Cibinuang',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: CircularProgressIndicator(color: Colors.amber),
                  ),
                )
              else if (_errorMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.amber.withOpacity(0.4)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: _loadLembaga,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else
                ..._lembagaList.map((item) {
                  final pengurusRaw = item['pengurus'];
                  final pengurus = pengurusRaw is List
                      ? pengurusRaw
                          .map((e) => Map<String, String>.from(
                                (e as Map).map((k, v) => MapEntry(k.toString(), v.toString())),
                              ))
                          .toList()
                      : <Map<String, String>>[];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _buildLembagaCard(
                      context,
                      nama: item['nama']?.toString() ?? '-',
                      pimpinan: item['pimpinan']?.toString() ?? '-',
                      deskripsi: item['deskripsi']?.toString() ?? '-',
                      pengurus: pengurus,
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  // Helper Widget Card Tanpa 'const' Berlebih pada Induk
  Widget _buildLembagaCard(
    BuildContext context, {
    required String nama,
    required String pimpinan,
    required String deskripsi,
    required List<Map<String, String>> pengurus,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => LembagaDetailScreen(
                  namaLembaga: nama,
                  pimpinan: pimpinan,
                  deskripsi: deskripsi,
                  pengurus: pengurus,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.groups, color: Colors.black87, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pimpinan: $pimpinan',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        deskripsi,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.white54,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
