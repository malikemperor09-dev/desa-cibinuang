import 'package:flutter/material.dart';
import '../screens/absensi_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/berita_screen.dart';
import '../screens/home_screen.dart';
import '../screens/layanan_screen.dart';
import '../screens/lembaga_desa_screen.dart';
import '../screens/pemerintahan_screen.dart';
import '../screens/peta_desa_screen.dart';
import '../screens/portal_warga_screen.dart';
import '../screens/profil_desa_screen.dart';
import '../services/api_service.dart';
import '../services/weather_service.dart';
import '../theme/app_theme.dart';
import 'page_transitions.dart';

class Navbar extends StatelessWidget {
  final String currentRouteKey;
  final bool showBackButton;

  const Navbar({
    super.key,
    this.currentRouteKey = '',
    this.showBackButton = true,
  });

  static void navigateToKey(BuildContext context, String key, {String currentKey = ''}) {
    if (key == currentKey && key.isNotEmpty) return;

    switch (key) {
      case 'beranda':
        Navigator.pushAndRemoveUntil(
          context,
          smoothPageRoute(const HomeScreen(), settings: const RouteSettings(name: '/')),
          (route) => false,
        );
        break;
      case 'profil':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const ProfilDesaScreen(), settings: const RouteSettings(name: '/profil')),
        );
        break;
      case 'pemerintahan':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const PemerintahanScreen(), settings: const RouteSettings(name: '/pemerintahan')),
        );
        break;
      case 'lembaga':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const LembagaDesaScreen(), settings: const RouteSettings(name: '/lembaga')),
        );
        break;
      case 'berita':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const BeritaScreen(), settings: const RouteSettings(name: '/berita')),
        );
        break;
      case 'layanan':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const LayananScreen(), settings: const RouteSettings(name: '/layanan')),
        );
        break;
      case 'portal':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const PortalWargaScreen(), settings: const RouteSettings(name: '/portal')),
        );
        break;
      case 'peta':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const PetaDesaScreen(), settings: const RouteSettings(name: '/peta')),
        );
        break;
      case 'absensi':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const AbsensiScreen(), settings: const RouteSettings(name: '/absensi')),
        );
        break;
      case 'admin':
        Navigator.pushReplacement(
          context,
          smoothPageRoute(const AdminDashboardScreen(), settings: const RouteSettings(name: '/admin')),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1160;
    final isTabletOrUp = screenWidth >= 680;
    final canGoBack =
        showBackButton && currentRouteKey != 'beranda' && Navigator.canPop(context);

    return Material(
      color: AppTheme.white,
      elevation: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. TOP CIVIC UTILITY BAR
          Container(
            width: double.infinity,
            color: AppTheme.forestGreen,
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : (isTabletOrUp ? 24 : 14),
              vertical: 6,
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppTheme.maxContentWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppTheme.warmSand,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                isTabletOrUp
                                    ? 'Portal Resmi Pemerintah Desa Cibinuang • Kec. Kuningan, Kab. Kuningan'
                                    : 'Pemdes Cibinuang • Kab. Kuningan',
                                style: AppTheme.body(
                                  size: 11.5,
                                  color: AppTheme.sageGreen,
                                  weight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Ringkasan cuaca mini aktual di topbar (jika sudah termuat)
                          ListenableBuilder(
                            listenable: WeatherService.instance,
                            builder: (context, _) {
                              final w = WeatherService.instance.data;
                              if (w == null) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      w.isNight
                                          ? Icons.nights_stay_outlined
                                          : Icons.wb_sunny_outlined,
                                      size: 13,
                                      color: AppTheme.warmSand,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${w.temperatureC.toStringAsFixed(0)}°C${isDesktop ? ' ${w.conditionLabel}' : ''}',
                                      style: AppTheme.body(
                                        size: 11.5,
                                        color: AppTheme.white,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          if (isDesktop) ...[
                            const Icon(Icons.mail_outline_rounded,
                                color: AppTheme.warmSand, size: 13),
                            const SizedBox(width: 5),
                            Text(
                              'pemdes@cibinuang.desa.id',
                              style: AppTheme.body(
                                size: 11.5,
                                color: AppTheme.sageGreen.withValues(alpha: 0.9),
                              ),
                            ),
                            const SizedBox(width: 14),
                          ],
                          if (isTabletOrUp) ...[
                            const Icon(Icons.call_outlined,
                                color: AppTheme.warmSand, size: 13),
                            const SizedBox(width: 4),
                            Text(
                              '(0232) 123456',
                              style: AppTheme.body(
                                size: 11.5,
                                color: AppTheme.sageGreen.withValues(alpha: 0.9),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          InkWell(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSm),
                            onTap: () => navigateToKey(
                              context,
                              'admin',
                              currentKey: currentRouteKey,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.warmSand.withValues(alpha: 0.2),
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusSm),
                                border: Border.all(
                                  color:
                                      AppTheme.warmSand.withValues(alpha: 0.55),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.admin_panel_settings_outlined,
                                    color: AppTheme.warmSand,
                                    size: 12.5,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    ApiService.isLoggedIn
                                        ? 'Panel Admin Aktif'
                                        : 'Portal Admin',
                                    style: AppTheme.label(
                                      size: 10.5,
                                      color: AppTheme.warmSand,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. MAIN HEADER BAR
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppTheme.white,
              border: Border(
                bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : (isTabletOrUp ? 24 : 14),
              vertical: isDesktop ? 12 : 10,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppTheme.maxContentWidth),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // KIRI: Tombol Back (jika ada) + Identitas Desa
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (canGoBack) ...[
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              tooltip: 'Kembali',
                              visualDensity: VisualDensity.compact,
                              style: IconButton.styleFrom(
                                backgroundColor: AppTheme.sageGreen,
                                foregroundColor: AppTheme.forestGreen,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusSm),
                                ),
                              ),
                              icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                              onTap: () => navigateToKey(
                                context,
                                'beranda',
                                currentKey: currentRouteKey,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 2, horizontal: 2),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.cream,
                                        borderRadius: BorderRadius.circular(
                                            AppTheme.radiusSm),
                                        border: Border.all(
                                            color: AppTheme.borderSubtle),
                                      ),
                                      child: Image.network(
                                        AppTheme.kuninganLogoUrl,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Icon(
                                          Icons.account_balance_rounded,
                                          color: AppTheme.forestGreen,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Desa Cibinuang',
                                            style: AppTheme.cardTitle(
                                              size: 16,
                                              weight: FontWeight.w700,
                                              color: AppTheme.forestGreen,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            'Kabupaten Kuningan • Jawa Barat',
                                            style: AppTheme.body(
                                              size: 11,
                                              color: AppTheme.inkMuted,
                                              weight: FontWeight.w500,
                                              height: 1.2,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // TENGAH/KANAN: Navigasi Horizontal Desktop atau Tombol Drawer Mobile/Tablet
                    if (isDesktop) ...[
                      const SizedBox(width: 16),
                      Flexible(
                        flex: 3,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _DesktopNavLink(
                                label: 'Beranda',
                                routeKey: 'beranda',
                                currentKey: currentRouteKey,
                              ),
                              _DesktopNavLink(
                                label: 'Profil',
                                routeKey: 'profil',
                                currentKey: currentRouteKey,
                              ),
                              _DesktopNavLink(
                                label: 'Pemerintahan',
                                routeKey: 'pemerintahan',
                                currentKey: currentRouteKey,
                              ),
                              _DesktopNavLink(
                                label: 'Lembaga',
                                routeKey: 'lembaga',
                                currentKey: currentRouteKey,
                              ),
                              _DesktopNavLink(
                                label: 'Berita',
                                routeKey: 'berita',
                                currentKey: currentRouteKey,
                              ),
                              _DesktopNavLink(
                                label: 'Peta',
                                routeKey: 'peta',
                                currentKey: currentRouteKey,
                              ),
                              _DesktopNavLink(
                                label: 'Absensi',
                                routeKey: 'absensi',
                                currentKey: currentRouteKey,
                              ),
                              const SizedBox(width: 4),
                              _buildServiceShortcut(context),
                              const SizedBox(width: 6),
                              _buildDirectAdminButton(context),
                            ],
                          ),
                        ),
                      ),
                    ]
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isTabletOrUp) ...[
                            OutlinedButton.icon(
                              style: AppTheme.secondaryOutlineStyle(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 8),
                              ),
                              onPressed: () => navigateToKey(
                                context,
                                'admin',
                                currentKey: currentRouteKey,
                              ),
                              icon: const Icon(
                                  Icons.admin_panel_settings_outlined,
                                  size: 16),
                              label: const Text('Admin'),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Builder(
                            builder: (ctx) => InkWell(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusSm),
                              onTap: () {
                                final scaffold = Scaffold.maybeOf(ctx);
                                if (scaffold != null && scaffold.hasEndDrawer) {
                                  scaffold.openEndDrawer();
                                } else {
                                  _showMobileMenuSheet(ctx);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppTheme.sageGreen,
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.radiusSm),
                                  border:
                                      Border.all(color: AppTheme.sageBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.menu_rounded,
                                      color: AppTheme.forestGreen,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Menu',
                                      style: AppTheme.label(
                                        size: 12.5,
                                        color: AppTheme.forestGreen,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceShortcut(BuildContext context) {
    final isServiceActive =
        currentRouteKey == 'layanan' || currentRouteKey == 'portal';

    return PopupMenuButton<String>(
      tooltip: 'Pelayanan Publik & Warga',
      offset: const Offset(0, 44),
      color: AppTheme.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      onSelected: (key) =>
          navigateToKey(context, key, currentKey: currentRouteKey),
      itemBuilder: (context) => [
        _popupItem(
          icon: Icons.description_outlined,
          title: 'Layanan Pengajuan Surat',
          subtitle: 'Ajukan surat domisili, SKU, SKTM online',
          value: 'layanan',
          selected: currentRouteKey == 'layanan',
        ),
        _popupItem(
          icon: Icons.forum_outlined,
          title: 'Portal Warga Digital',
          subtitle: 'Lacak berkas, pengaduan warga & agenda',
          value: 'portal',
          selected: currentRouteKey == 'portal',
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isServiceActive ? AppTheme.warmSand : AppTheme.forestGreen,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.assignment_turned_in_outlined,
              size: 16,
              color: isServiceActive ? AppTheme.deepForest : AppTheme.white,
            ),
            const SizedBox(width: 7),
            Text(
              'Layanan Warga',
              style: AppTheme.label(
                size: 12.5,
                color: isServiceActive ? AppTheme.deepForest : AppTheme.white,
                letterSpacing: 0.1,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: isServiceActive ? AppTheme.deepForest : AppTheme.white,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDirectAdminButton(BuildContext context) {
    final isAdminActive = currentRouteKey == 'admin';

    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () =>
          navigateToKey(context, 'admin', currentKey: currentRouteKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: isAdminActive ? AppTheme.warmSand : AppTheme.warmSandLight,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          border: Border.all(
            color: isAdminActive ? AppTheme.warmSandDark : AppTheme.warmSand,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ApiService.isLoggedIn
                  ? Icons.verified_user_outlined
                  : Icons.admin_panel_settings_outlined,
              size: 15,
              color: AppTheme.deepForest,
            ),
            const SizedBox(width: 5),
            Text(
              'Dashboard Admin',
              style: AppTheme.label(
                size: 12,
                color: AppTheme.deepForest,
                weight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _popupItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    bool selected = false,
  }) {
    return PopupMenuItem<String>(
      value: value,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: selected ? AppTheme.forestGreen : AppTheme.sageGreen,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Icon(
              icon,
              size: 17,
              color: selected ? AppTheme.white : AppTheme.forestGreen,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.heading(
                    size: 13.5,
                    color: AppTheme.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTheme.body(
                    size: 11.5,
                    color: AppTheme.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showMobileMenuSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: NavigationMenuList(
          currentRouteKey: currentRouteKey,
          onSelect: (key) {
            Navigator.pop(ctx);
            navigateToKey(context, key, currentKey: currentRouteKey);
          },
        ),
      ),
    );
  }
}

class _DesktopNavLink extends StatelessWidget {
  final String label;
  final String routeKey;
  final String currentKey;

  const _DesktopNavLink({
    required this.label,
    required this.routeKey,
    required this.currentKey,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = routeKey == currentKey;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        onTap: () =>
            Navbar.navigateToKey(context, routeKey, currentKey: currentKey),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: isActive
                ? AppTheme.sageGreen.withValues(alpha: 0.75)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTheme.label(
                  size: 12.5,
                  weight: isActive ? FontWeight.w700 : FontWeight.w600,
                  color: isActive ? AppTheme.forestGreen : AppTheme.inkSecondary,
                  letterSpacing: 0.05,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: isActive ? 18 : 0,
                height: 2,
                decoration: BoxDecoration(
                  color: AppTheme.warmSandDark,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Daftar menu navigasi terstruktur untuk Drawer Mobile & Tablet.
class NavigationMenuList extends StatelessWidget {
  final String currentRouteKey;
  final ValueChanged<String> onSelect;

  const NavigationMenuList({
    super.key,
    required this.currentRouteKey,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: [
        _sectionTitle('Informasi Publik Desa'),
        _tile(Icons.home_outlined, 'Beranda Utama', 'beranda'),
        _tile(Icons.landscape_outlined, 'Profil & Statistik Desa', 'profil'),
        _tile(Icons.account_balance_outlined, 'Pemerintahan Desa', 'pemerintahan'),
        _tile(Icons.groups_2_outlined, 'Lembaga Kemasyarakatan', 'lembaga'),
        _tile(Icons.newspaper_outlined, 'Kabar & Berita Desa', 'berita'),
        _tile(Icons.map_outlined, 'Peta & Batas Wilayah', 'peta'),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1),
        ),
        _sectionTitle('Layanan Masyarakat'),
        _tile(Icons.description_outlined, 'Layanan Pengajuan Surat', 'layanan'),
        _tile(Icons.forum_outlined, 'Portal Warga & Pengaduan', 'portal'),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1),
        ),
        _sectionTitle('Sistem Internal Aparatur'),
        _tile(Icons.badge_outlined, 'Absensi Perangkat Desa', 'absensi'),
        _tile(Icons.space_dashboard_outlined, 'Dashboard Administrator', 'admin'),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, top: 6, bottom: 6),
      child: Text(
        text,
        style: AppTheme.eyebrow(
          size: 11.5,
          color: AppTheme.inkMuted,
        ),
      ),
    );
  }

  Widget _tile(IconData icon, String label, String key) {
    final active = currentRouteKey == key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? AppTheme.forestGreen : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          onTap: () => onSelect(key),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: active ? AppTheme.warmSand : AppTheme.forestGreen,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: AppTheme.body(
                      size: 14,
                      weight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? AppTheme.white : AppTheme.inkPrimary,
                    ),
                  ),
                ),
                if (active)
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppTheme.warmSand,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
