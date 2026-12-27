import 'package:flutter/material.dart';
import '../widgets/app_scaffold.dart';

class LembagaDetailScreen extends StatelessWidget {
  final String namaLembaga;
  final String pimpinan;
  final String deskripsi;
  final List<Map<String, String>> pengurus;

  const LembagaDetailScreen({
    super.key,
    required this.namaLembaga,
    required this.pimpinan,
    required this.deskripsi,
    this.pengurus = const [],
  });

  @override
  Widget build(BuildContext context) {
    final strukturPengurus = pengurus.isNotEmpty
        ? pengurus
        : [
            {'jabatan': 'Ketua / Pimpinan', 'nama': pimpinan},
            {'jabatan': 'Sekretaris', 'nama': 'Tim Administrasi & Kesekretariatan'},
            {'jabatan': 'Bendahara', 'nama': 'Pengelolaan Keuangan & Anggaran'},
            {'jabatan': 'Seksi / Bidang Operasional', 'nama': 'Koordinasi Program Kerja Desa'},
          ];

    return AppScaffold(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tombol Kembali
              TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back, color: Colors.amber),
                label: const Text(
                  'Kembali ke Daftar Lembaga',
                  style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),

              // Header Lembaga
              Center(
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 36,
                      backgroundColor: Colors.amber,
                      child: Icon(Icons.groups, size: 40, color: Colors.black87),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      namaLembaga,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pimpinan: $pimpinan',
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Kartu Profil & Deskripsi Lengkap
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
                      'Tentang Lembaga:',
                      style: TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      deskripsi,
                      style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Struktur Kepengurusan Hierarki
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
                      'Struktur Kepengurusan:',
                      style: TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...strukturPengurus.map(
                      (p) => _buildPengurusItem(
                        p['jabatan'] ?? '-',
                        p['nama'] ?? '-',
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

  Widget _buildPengurusItem(String jabatan, String nama) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Icon(Icons.person_pin, color: Colors.amber, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  jabatan,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                Text(
                  nama,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
