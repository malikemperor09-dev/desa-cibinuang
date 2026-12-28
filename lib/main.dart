import 'package:flutter/material.dart';
import 'screens/absensi_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/berita_screen.dart';
import 'screens/home_screen.dart';
import 'screens/layanan_screen.dart';
import 'screens/lembaga_desa_screen.dart';
import 'screens/pemerintahan_screen.dart';
import 'screens/peta_desa_screen.dart';
import 'screens/portal_warga_screen.dart';
import 'screens/profil_desa_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/page_transitions.dart';

void main() {
  runApp(const DesaCibinuangApp());
}

class DesaCibinuangApp extends StatelessWidget {
  const DesaCibinuangApp({super.key});

  static Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final rawName = (settings.name ?? '/').split('?').first.toLowerCase();
    Widget page;
    switch (rawName) {
      case '/profil':
        page = const ProfilDesaScreen();
        break;
      case '/pemerintahan':
        page = const PemerintahanScreen();
        break;
      case '/lembaga':
        page = const LembagaDesaScreen();
        break;
      case '/berita':
        page = const BeritaScreen();
        break;
      case '/layanan':
        page = const LayananScreen();
        break;
      case '/portal':
      case '/lacak':
        page = const PortalWargaScreen();
        break;
      case '/peta':
        page = const PetaDesaScreen();
        break;
      case '/absensi':
        page = const AbsensiScreen();
        break;
      case '/admin':
        page = const AdminDashboardScreen();
        break;
      case '/':
      default:
        page = const HomeScreen();
        break;
    }
    return smoothPageRoute(page, settings: settings);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pemerintah Desa Cibinuang — Sistem Informasi & Pelayanan Publik',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
      ),
      initialRoute: '/',
      onGenerateRoute: _onGenerateRoute,
    );
  }
}
