import 'package:flutter/material.dart';
import '../screens/home_screen.dart';
import '../screens/profil_desa_screen.dart';
import '../screens/pemerintahan_screen.dart';
import '../screens/lembaga_desa_screen.dart';
import '../screens/layanan_screen.dart';
import '../screens/berita_screen.dart';
import '../screens/portal_warga_screen.dart';
import '../screens/absensi_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import 'page_transitions.dart';
import '../screens/peta_desa_screen.dart';

class Navbar extends StatefulWidget {
  final bool showBackButton;

  const Navbar({
    super.key,
    this.showBackButton = true,
  });

  @override
  State<Navbar> createState() => _NavbarState();
}

class _NavbarState extends State<Navbar> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;

    return Column(
      children: [
        // BAGIAN ATAS: LOGO, NAMA DESA, KONTAK, & MENU
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: Colors.transparent,
          child: SafeArea(
            bottom: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. LOGO & JUDUL DESA (Dilindungi Flexible agar tidak meluap)
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.showBackButton && Navigator.canPop(context))
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          tooltip: 'Kembali',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => Navigator.pop(context),
                        ),
                      if (widget.showBackButton && Navigator.canPop(context))
                        const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          Navigator.pushAndRemoveUntil(
                            context,
                            smoothPageRoute(const HomeScreen()),
                            (route) => false,
                          );
                        },
                        child: Row(
  children: [
    // Menggunakan Image.network untuk mengambil logo Kabupaten Kuningan langsung dari URL
    Container(
      width: 32,
      height: 32,
      child: Image.network(
        'https://upload.wikimedia.org/wikipedia/commons/5/5c/Logo_Kabupaten_kuningan.jpg?utm_source=gor.wikipedia.org&utm_campaign=index&utm_content=original',
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.amber,
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          // Fallback jika URL gagal dimuat
          return const Icon(Icons.shield, color: Colors.amber, size: 28);
        },
      ),
    ),
                            const SizedBox(width: 6),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Text(
                                  'DESA CIBINUANG',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. INFORMASI KONTAK (Hanya tampil jika layar cukup lebar > 550px)
                if (screenWidth > 550)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.email, color: Colors.amber, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'pemdes@cibinuang.desa.id',
                        style: TextStyle(color: Colors.white70, fontSize: 10),
                      ),
                      SizedBox(width: 10),
                      Icon(Icons.phone, color: Colors.amber, size: 12),
                      SizedBox(width: 4),
                      Text(
                        '(0232) 123456',
                        style: TextStyle(color: Colors.white70, fontSize: 10),
                      ),
                    ],
                  ),

                // 3. POPUP MENU GARIS TIGA
                PopupMenuButton<String>(
                  color: const Color(0xFF1E1E1E).withOpacity(0.92),
                  elevation: 8,
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.menu,
                    color: Colors.white,
                    size: 26,
                  ),
                  tooltip: 'Menu Navigasi',
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.white.withOpacity(0.2)),
                  ),
                  onSelected: (value) {
                    switch (value) {
                      case 'beranda':
                        Navigator.pushAndRemoveUntil(
                          context,
                          smoothPageRoute(const HomeScreen()),
                          (route) => false,
                        );
                        break;
                      case 'profil':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const ProfilDesaScreen()),
                        );
                        break;
                      case 'pemerintahan':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const PemerintahanScreen()),
                        );
                        break;
                      case 'lembaga':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const LembagaDesaScreen()),
                        );
                        break;
                      case 'layanan':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const LayananScreen()),
                        );
                        break;
                      case 'berita':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const BeritaScreen()),
                        );
                        break;
                      case 'portal':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const PortalWargaScreen()),
                        );
                        break;
                      case 'peta':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const PetaDesaScreen()),
                          );
                          break;
                      case 'absensi':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const AbsensiScreen()),
                        );
                        break;
                      case 'admin':
                        Navigator.pushReplacement(
                          context,
                          smoothPageRoute(const AdminDashboardScreen()),
                        );
                        break;
                    }
                  },
                  itemBuilder: (BuildContext context) => [
                    _buildMenuItem(Icons.home, 'Beranda Utama', 'beranda', isHighlight: true),
                    const PopupMenuDivider(),
                    _buildMenuItem(Icons.info_outline, 'Profil Desa', 'profil'),
                    _buildMenuItem(Icons.account_balance, 'Pemerintahan', 'pemerintahan'),
                    _buildMenuItem(Icons.groups, 'Lembaga Desa', 'lembaga'),
                    _buildMenuItem(Icons.design_services, 'Layanan Mandiri', 'layanan'),
                    _buildMenuItem(Icons.newspaper, 'Berita Desa', 'berita'),
                    _buildMenuItem(Icons.how_to_reg, 'Portal Warga Digital', 'portal'),
                    _buildMenuItem(Icons.map, 'Peta & Lokasi Desa', 'peta'),
                    _buildMenuItem(Icons.badge, 'Absensi Perangkat Desa', 'absensi'),
                    const PopupMenuDivider(),
                    _buildMenuItem(Icons.dashboard_customize, 'Dashboard Admin', 'admin', isHighlight: true),
                  ],
                ),
              ],
            ),
          ),
        ),

        // TEKS BERJALAN CONTINUOUS (MARQUEE)
        Container(
          width: double.infinity,
          color: Colors.black.withOpacity(0.35),
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
          child: Row(
            children: [
              const Icon(Icons.announcement, color: Colors.amber, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: _animationController,
                    builder: (context, child) {
                      double offsetHorizontal = 0.90 - (_animationController.value * 1.5);
                      return FractionalTranslation(
                        translation: Offset(offsetHorizontal, 0),
                        child: child,
                      );
                    },
                    child: const Text(
                      'Selamat Datang di Sistem Informasi dan Pelayanan Publik Terpadu Pemerintah Desa Cibinuang Kecamatan Kuningan Kabupaten Kuningan Jawa Barat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  PopupMenuItem<String> _buildMenuItem(
    IconData icon,
    String title,
    String value, {
    bool isHighlight = false,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            icon,
            color: isHighlight ? Colors.amber : Colors.white70,
            size: 18,
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
              color: isHighlight ? Colors.amber : Colors.white,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}