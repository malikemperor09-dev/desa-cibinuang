import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../theme/app_theme.dart';
import 'footer.dart';
import 'navbar.dart';
import 'scroll_motion.dart';
import 'weather_widgets.dart';

class AppScaffold extends StatefulWidget {
  final Widget child;
  final String currentRouteKey;
  final Color? backgroundColor;

  const AppScaffold({
    super.key,
    required this.child,
    this.currentRouteKey = '',
    this.backgroundColor,
  });

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  final ScrollController _pageScrollController = ScrollController();
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _pageScrollController.addListener(_handlePageScroll);
    WeatherService.instance.ensureLoaded();
  }

  void _handlePageScroll() {
    if (!_pageScrollController.hasClients) return;
    _scrollOffsetNotifier.value = _pageScrollController.offset;
  }

  @override
  void dispose() {
    _pageScrollController
      ..removeListener(_handlePageScroll)
      ..dispose();
    _scrollOffsetNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final showMobileBottomNav = screenWidth < 720;

    return ListenableBuilder(
      listenable: WeatherService.instance,
      builder: (context, _) {
        final mood =
            WeatherVisualMood.fromWeather(WeatherService.instance.data);

        return Scaffold(
          backgroundColor: widget.backgroundColor ?? mood.surfaceTint,
          endDrawer: Drawer(
            backgroundColor: AppTheme.white,
            surfaceTintColor: Colors.transparent,
            width: 300,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 18, 14, 16),
                    decoration: const BoxDecoration(
                      color: AppTheme.forestGreen,
                      border: Border(
                        bottom: BorderSide(color: AppTheme.warmSand, width: 2.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          padding: const EdgeInsets.all(3.5),
                          decoration: BoxDecoration(
                            color: AppTheme.white,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSm),
                          ),
                          child: Image.asset(
                            AppTheme.navbarLogoAsset,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Desa Cibinuang',
                                style: AppTheme.cardTitle(
                                  size: 17,
                                  color: AppTheme.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Kabupaten Kuningan • Jawa Barat',
                                style: AppTheme.caption(
                                  size: 11.5,
                                  color: AppTheme.warmSand,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded,
                              color: AppTheme.white),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: NavigationMenuList(
                      currentRouteKey: widget.currentRouteKey,
                      onSelect: (key) {
                        Navigator.pop(context);
                        Navbar.navigateToKey(
                          context,
                          key,
                          currentKey: widget.currentRouteKey,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: showMobileBottomNav
              ? _MobileQuickNavBar(currentRouteKey: widget.currentRouteKey)
              : null,
          body: PageScrollScope(
            scrollOffset: _scrollOffsetNotifier,
            child: Column(
              children: [
                Navbar(currentRouteKey: widget.currentRouteKey),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, viewportConstraints) {
                      return SingleChildScrollView(
                        controller: _pageScrollController,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: viewportConstraints.maxHeight,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              widget.child,
                              Footer(currentRouteKey: widget.currentRouteKey),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Navigasi bawah khusus Android / layar Mobile agar layanan utama mudah dijangkau ibu jari.
class _MobileQuickNavBar extends StatelessWidget {
  final String currentRouteKey;

  const _MobileQuickNavBar({required this.currentRouteKey});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.white,
        border: Border(top: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(context, Icons.home_outlined, 'Beranda', 'beranda'),
              _navItem(
                  context, Icons.description_outlined, 'Layanan', 'layanan'),
              _navItem(context, Icons.forum_outlined, 'Warga', 'portal'),
              _navItem(context, Icons.newspaper_outlined, 'Berita', 'berita'),
              _navItem(context, Icons.admin_panel_settings_outlined, 'Admin',
                  'admin'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    BuildContext context,
    IconData icon,
    String label,
    String key,
  ) {
    final active = currentRouteKey == key;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        onTap: () => Navbar.navigateToKey(
          context,
          key,
          currentKey: currentRouteKey,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: active ? AppTheme.forestGreen : AppTheme.inkMuted,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppTheme.label(
                  size: 11,
                  weight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? AppTheme.forestGreen : AppTheme.inkMuted,
                  letterSpacing: 0.05,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
