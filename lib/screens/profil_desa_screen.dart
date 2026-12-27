import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class ProfilDesaScreen extends StatefulWidget {
  const ProfilDesaScreen({super.key});

  @override
  State<ProfilDesaScreen> createState() => _ProfilDesaScreenState();
}

class _ProfilDesaScreenState extends State<ProfilDesaScreen> {
  Map<String, dynamic>? _profil;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProfil();
  }

  Future<void> _loadProfil() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchProfil();
      if (!mounted) return;
      setState(() {
        _profil = data;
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

  IconData _iconFromKey(String? key) {
    switch (key) {
      case 'people':
        return Icons.people;
      case 'landscape':
        return Icons.landscape;
      case 'home':
        return Icons.home;
      case 'local_library':
        return Icons.local_library;
      case 'home_work':
        return Icons.home_work;
      case 'nature_people':
        return Icons.nature_people;
      default:
        return Icons.analytics;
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
              // Header Judul Halaman
              const Center(
                child: Column(
                  children: [
                    Text(
                      'PROFIL DESA CIBINUANG',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Mengenal lebih dekat sejarah, visi misi, dan statistik Desa Cibinuang',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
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
                        onPressed: _loadProfil,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else ...[
                // 1. Kartu Sejarah Desa
                _buildGlassCard(
                  title: 'Sejarah Desa',
                  content: _profil?['sejarah']?.toString() ?? '-',
                ),
                const SizedBox(height: 24),

                // 2. Kartu Visi & Misi Desa
                _buildGlassCard(
                  title: 'Visi & Misi',
                  content:
                      'VISI:\n"${_profil?['visi']?.toString() ?? '-'}"\n\n'
                      'MISI:\n${_profil?['misi']?.toString() ?? '-'}',
                ),
                const SizedBox(height: 30),

                // 3. SEKSI STATISTIK DESA
                const Text(
                  'Statistik & Demografi Desa',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: ((_profil?['statistik'] as List?) ?? []).map((item) {
                    final map = Map<String, dynamic>.from(item as Map);
                    return _buildStatItem(
                      _iconFromKey(map['icon']?.toString()),
                      map['value']?.toString() ?? '-',
                      map['label']?.toString() ?? '-',
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Helper Card Kaca Transparan untuk Sejarah & Visi Misi
  Widget _buildGlassCard({required String title, required String content}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.amber,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: const TextStyle(fontSize: 14, color: Colors.white, height: 1.5),
          ),
        ],
      ),
    );
  }

  // Helper Kartu Item Statistik Desa
  Widget _buildStatItem(IconData icon, String value, String label) {
    return Container(
      width: 200,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.amber, size: 32),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
