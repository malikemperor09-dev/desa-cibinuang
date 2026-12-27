import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class PemerintahanScreen extends StatefulWidget {
  const PemerintahanScreen({super.key});

  @override
  State<PemerintahanScreen> createState() => _PemerintahanScreenState();
}

class _PemerintahanScreenState extends State<PemerintahanScreen> {
  List<Map<String, dynamic>> _officials = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchPemerintahan();
      if (!mounted) return;
      setState(() {
        _officials = data;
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
    final topList = _officials.where((e) => e['level'] == 'top').toList();
    final midList = _officials.where((e) => e['level'] == 'mid').toList();
    final subList = _officials.where((e) => e['level'] == 'sub').toList();

    return AppScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 30),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 950),
          child: Column(
            children: [
              // Header Judul
              const Center(
                child: Column(
                  children: [
                    Text(
                      'STRUKTUR PEMERINTAHAN DESA',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Bagan Hirarki Aparatur & Perangkat Desa Cibinuang',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: CircularProgressIndicator(color: Colors.amber),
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
                        onPressed: _loadData,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else
                // BAGAN ORGANISASI POHON (ANTI-OVERFLOW DENGAN WRAP)
                Column(
                  children: [
                    // --- LEVEL 1: KEPALA DESA ---
                    ...topList.map(
                      (p) => _buildOfficialCard(
                        nama: p['nama']?.toString() ?? '-',
                        jabatan: p['jabatan']?.toString() ?? '-',
                        isTopLevel: true,
                      ),
                    ),

                    if (topList.isNotEmpty && midList.isNotEmpty)
                      _buildVerticalLine(height: 16),

                    // --- LEVEL 2: SEKRETARIS DESA ---
                    ...midList.map(
                      (p) => _buildOfficialCard(
                        nama: p['nama']?.toString() ?? '-',
                        jabatan: p['jabatan']?.toString() ?? '-',
                        isMidLevel: true,
                      ),
                    ),

                    if (subList.isNotEmpty) ...[
                      _buildVerticalLine(height: 10),
                      Container(
                        width: 416,
                        height: 2,
                        color: Colors.amber,
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 8,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: subList
                            .map(
                              (p) => _buildConnectedSubNode(
                                nama: p['nama']?.toString() ?? '-',
                                jabatan: p['jabatan']?.toString() ?? '-',
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper Node Sub-Jabatan
  Widget _buildConnectedSubNode({
    required String nama,
    required String jabatan,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildVerticalLine(height: 12),
        _buildOfficialCard(
          nama: nama,
          jabatan: jabatan,
        ),
      ],
    );
  }

  // Widget Garis Penghubung Vertikal
  Widget _buildVerticalLine({required double height}) {
    return Container(
      width: 2,
      height: height,
      color: Colors.amber,
    );
  }

  // Helper Kartu Aparatur Perangkat Desa
  Widget _buildOfficialCard({
    required String nama,
    required String jabatan,
    bool isTopLevel = false,
    bool isMidLevel = false,
  }) {
    double width = isTopLevel ? 240 : (isMidLevel ? 210 : 130);

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      decoration: BoxDecoration(
        color: isTopLevel
            ? Colors.amber.withOpacity(0.25)
            : (isMidLevel
                ? Colors.amber.withOpacity(0.18)
                : Colors.white.withOpacity(0.15)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isTopLevel
              ? Colors.amber
              : (isMidLevel
                  ? Colors.amber.shade300
                  : Colors.white.withOpacity(0.25)),
          width: isTopLevel ? 2 : 1,
        ),
        boxShadow: isTopLevel
            ? [
                BoxShadow(
                  color: Colors.amber.withOpacity(0.2),
                  blurRadius: 10,
                  spreadRadius: 2,
                )
              ]
            : [],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: isTopLevel ? 26 : 16,
            backgroundColor: isTopLevel ? Colors.amber : Colors.amber.shade200,
            child: Icon(
              Icons.person,
              color: Colors.black,
              size: isTopLevel ? 30 : 18,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            nama,
            style: TextStyle(
              color: Colors.white,
              fontSize: isTopLevel ? 15 : 10.5,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            jabatan,
            style: TextStyle(
              color: isTopLevel ? Colors.amber : Colors.amberAccent,
              fontSize: isTopLevel ? 11 : 9,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
