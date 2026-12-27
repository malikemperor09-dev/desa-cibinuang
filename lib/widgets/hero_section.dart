import 'package:flutter/material.dart';
import '../screens/profil_desa_screen.dart';
import '../screens/layanan_screen.dart';
import '../widgets/page_transitions.dart';

class HeroSection extends StatelessWidget {
  const HeroSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
      color: Colors.transparent, // DIBUAT TRANSPARAN
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SELAMAT DATANG DI WEBSITE RESMI',
                style: TextStyle(
                  color: Colors.amber,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Desa Cibinuang Mandiri &\nBerbudaya',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pusat informasi layanan publik, transparansi pemerintahan, dan potensi wisata Desa Cibinuang.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  ElevatedButton(
  style: ElevatedButton.styleFrom(
    backgroundColor: Colors.amber,
    foregroundColor: Colors.black,
    elevation: 4, // Memberikan efek kedalaman bayangan saat disentuh
    shadowColor: Colors.amberAccent,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    ),
  ),
  onPressed: () {
    Navigator.push(
      context,
      smoothPageRoute(const ProfilDesaScreen()), // Menggunakan transisi smooth
    );
  },
  child: const Text(
    'Jelajahi Desa',
    style: TextStyle(fontWeight: FontWeight.bold),
  ),
),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const LayananScreen(),
                        ),
                      );
                    },
                    child: const Text('Layanan Mandiri'),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}