import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'scroll_motion.dart';

/// Model data unit usaha warga Desa Cibinuang (terhubung penuh ke tabel `umkm` di database backend).
class UmkmProductItem {
  final int? id;
  final String name;
  final String category;
  final String producer;
  final String location;
  final String description;
  final String highlightInfo;
  final String contactWa;
  final String imageUrl;

  const UmkmProductItem({
    this.id,
    required this.name,
    required this.category,
    required this.producer,
    required this.location,
    required this.description,
    required this.highlightInfo,
    this.contactWa = '',
    required this.imageUrl,
  });

  factory UmkmProductItem.fromApi(Map<String, dynamic> map) {
    final rawFoto = map['foto_url']?.toString() ?? '';
    return UmkmProductItem(
      id: (map['id'] as num?)?.toInt(),
      name: map['nama']?.toString() ?? '-',
      category: map['kategori']?.toString() ?? 'UMKM Desa',
      producer: map['pelaku_usaha']?.toString() ?? 'Warga Desa Cibinuang',
      location: map['lokasi']?.toString() ?? 'Desa Cibinuang',
      description: map['deskripsi']?.toString() ?? '',
      highlightInfo: map['info_unggulan']?.toString().trim().isNotEmpty == true
          ? map['info_unggulan'].toString()
          : 'Produk Lokal Desa Cibinuang',
      contactWa: map['kontak_wa']?.toString() ?? '',
      imageUrl: ApiService.resolveImageUrl(rawFoto),
    );
  }
}

/// Seksi Katalog UMKM & Produk Unggulan Desa Cibinuang dengan Horizontal Scrolling terisolasi,
/// navigasi panah kiri-kanan desktop, dukungan drag/swipe & trackpad, indikator posisi halus,
/// serta interaksi 3D perspective tilt saat hover (dan feedback tekan lembut pada layar sentuh).
class UmkmCatalogSection extends StatefulWidget {
  const UmkmCatalogSection({super.key});

  static const List<UmkmProductItem> catalogItems = [
    UmkmProductItem(
      name: 'Rangginang & Ketempling Gurih Cibinuang',
      category: 'Olahan Pangan Tradisional',
      producer: 'Kelompok Wanita Tani (KWT) Fawase',
      location: 'Kampung Cikopo, Desa Cibinuang',
      description:
          'Camilan renyah khas Kuningan berbahan beras ketan dan singkong pilihan hasil kebun warga dengan bumbu rempah alami tanpa pengawet.',
      highlightInfo: 'Kemasan 250g & 500g • Binaan KWT Desa',
      imageUrl:
          'https://images.unsplash.com/photo-1599490659213-e2b9527bd087?auto=format&fit=crop&w=900&q=80',
    ),
    UmkmProductItem(
      name: 'Emping Melinjo & Gemblong Ketan Asli',
      category: 'Camilan Khas Kuningan',
      producer: 'Sentra Industri Rumahan Warga',
      location: 'Dusun Kordon, Desa Cibinuang',
      description:
          'Emping melinjo tumbuk tradisional dan olahan gemblong bercita rasa gurih-manis yang diproduksi harian oleh perajin rumahan.',
      highlightInfo: 'Produksi Harian • Siap Kirim Luar Kota',
      imageUrl:
          'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?auto=format&fit=crop&w=900&q=80',
    ),
    UmkmProductItem(
      name: 'Aneka Keripik Pisang, Singkong & Bayam',
      category: 'Olahan Hasil Pertanian',
      producer: 'UMKM Mitra BUMDes Masagi',
      location: 'Desa Cibinuang, Kec. Kuningan',
      description:
          'Pemanfaatan panen pekarangan dan ladang petani lokal menjadi keripik sayur serta umbi renyah bernilai ekonomi keluarga.',
      highlightInfo: 'Bahan Pertanian Lokal • Kemasan Higienis',
      imageUrl:
          'https://images.unsplash.com/photo-1621447504864-d8686e12698c?auto=format&fit=crop&w=900&q=80',
    ),
    UmkmProductItem(
      name: 'Tahu Segar & Kuliner Golono Khas Kuningan',
      category: 'Kuliner & Pangan Harian',
      producer: 'Pengrajin Tahu & Kuliner Lokal',
      location: 'Blok Pasar & Pemukiman Cibinuang',
      description:
          'Olahan kedelai bertekstur lembut serta sajian golono ampas tahu berbumbu tradisional yang menjadi ikon kuliner merakyat Kuningan.',
      highlightInfo: 'Segar Setiap Pagi • Bahan Kedelai Pilihan',
      imageUrl:
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=900&q=80',
    ),
    UmkmProductItem(
      name: 'Beras Sawah & Hasil Kebun Lereng Cibinuang',
      category: 'Komoditas Pertanian Desa',
      producer: 'Gabungan Kelompok Tani Cibinuang',
      location: 'Lahan Sawah & Perbukitan Cibinuang',
      description:
          'Beras pulen hasil pengairan hulu sungai alami serta hasil bumi musiman yang dipasarkan langsung dari petani Desa Cibinuang.',
      highlightInfo: 'Panen Petani Lokal • Mitra BUMDes Masagi',
      imageUrl:
          'https://images.unsplash.com/photo-1586201375761-83865001e31c?auto=format&fit=crop&w=900&q=80',
    ),
    UmkmProductItem(
      name: 'Olahan Pempek Ikan & Cuko Rumahan',
      category: 'Kuliner Rumahan',
      producer: 'Usaha Kuliner Ibu Rumah Tangga',
      location: 'Kampung Cikopo, Desa Cibinuang',
      description:
          'Inovasi produk olahan ikan segar dengan kuah cuko gula aren kental dalam kemasan vakum praktis untuk pemesanan dalam dan luar daerah.',
      highlightInfo: 'Tersedia Kemasan Vakum • Pemesanan Online',
      imageUrl:
          'https://images.unsplash.com/photo-1565557623262-b51c2513a641?auto=format&fit=crop&w=900&q=80',
    ),
  ];

  @override
  State<UmkmCatalogSection> createState() => _UmkmCatalogSectionState();
}

class _UmkmCatalogSectionState extends State<UmkmCatalogSection> {
  late final ScrollController _scrollController;
  List<UmkmProductItem> _items = [];
  bool _isLoading = true;
  String? _errorMessage;
  double _scrollProgress = 0.0;
  bool _canScrollLeft = false;
  bool _canScrollRight = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_syncScrollMetrics);
    _loadUmkmFromApi();
  }

  Future<void> _loadUmkmFromApi() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final rows = await ApiService.fetchUmkm();
      if (!mounted) return;
      setState(() {
        _items = rows.map(UmkmProductItem.fromApi).toList();
        _isLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncScrollMetrics();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _syncScrollMetrics() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final maxExtent = pos.maxScrollExtent;
    final offset = pos.pixels.clamp(0.0, maxExtent);
    final nextProgress = maxExtent <= 0 ? 1.0 : (offset / maxExtent).clamp(0.0, 1.0);
    final nextLeft = offset > 4.0;
    final nextRight = offset < (maxExtent - 4.0);

    if ((nextProgress - _scrollProgress).abs() > 0.005 ||
        nextLeft != _canScrollLeft ||
        nextRight != _canScrollRight) {
      setState(() {
        _scrollProgress = nextProgress;
        _canScrollLeft = nextLeft;
        _canScrollRight = nextRight;
      });
    }
  }

  void _scrollByStep(double step) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final target = (pos.pixels + step).clamp(0.0, pos.maxScrollExtent);
    final reduceMotion = PageScrollScope.prefersReducedMotion(context);

    if (reduceMotion) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Mendukung konversi roda mouse vertikal (Shift+Scroll atau wheel di area track) jika user menggulir di atas katalog
  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _scrollController.hasClients) {
      // Hanya tangani jika ada delta horizontal dari trackpad; biarkan scroll vertikal halaman tetap mulus
      if (event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()) {
        final pos = _scrollController.position;
        final next = (pos.pixels + event.scrollDelta.dx)
            .clamp(0.0, pos.maxScrollExtent);
        _scrollController.jumpTo(next);
      }
    }
  }

  void _showUmkmDetailDialog(BuildContext context, UmkmProductItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 6),
        contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.category,
              style: AppTheme.eyebrow(color: AppTheme.warmSandDark),
            ),
            const SizedBox(height: 6),
            Text(
              item.name,
              style: AppTheme.cardTitle(size: 20, color: AppTheme.forestGreen),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: Image.network(
                      item.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: AppTheme.sageGreen,
                        child: const Icon(
                          Icons.storefront_outlined,
                          size: 42,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  item.description,
                  style: AppTheme.body(size: 14.5, color: AppTheme.inkPrimary),
                ),
                const Divider(height: 24),
                _detailMetaRow(
                    Icons.groups_2_outlined, 'Pelaku Usaha', item.producer),
                const SizedBox(height: 8),
                _detailMetaRow(
                    Icons.place_outlined, 'Lokasi Produksi', item.location),
                const SizedBox(height: 8),
                _detailMetaRow(Icons.verified_outlined, 'Keterangan Produk',
                    item.highlightInfo),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.sageGreen,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Text(
                    item.contactWa.trim().isNotEmpty
                        ? 'Informasi pemesanan & kemitraan UMKM dapat menghubungi: ${item.contactWa} atau Sekretariat BUMDes Masagi di Balai Desa Cibinuang.'
                        : 'Informasi pemesanan & kemitraan UMKM dapat menghubungi Sekretariat BUMDes Masagi di Balai Desa Cibinuang: (0232) 123456.',
                    style: AppTheme.caption(
                      size: 12.5,
                      color: AppTheme.forestGreen,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            style: AppTheme.primaryButtonStyle(),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup Katalog'),
          ),
        ],
      ),
    );
  }

  Widget _detailMetaRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: AppTheme.forestGreen),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: AppTheme.caption(size: 13, color: AppTheme.inkMuted),
              children: [
                TextSpan(text: '$label: '),
                TextSpan(
                  text: value,
                  style: AppTheme.body(
                    size: 13,
                    color: AppTheme.inkPrimary,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_syncScrollMetrics)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 900;
    final isMobile = screenWidth < 600;
    final cardWidth = isMobile ? 276.0 : (isDesktop ? 318.0 : 296.0);
    final trackHeight = isMobile ? 396.0 : 412.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ContentContainer(
          child: SectionHeading(
            eyebrow: 'Potensi Ekonomi & Produk Lokal',
            title: 'Katalog UMKM Desa Cibinuang',
            subtitle:
                'Produk olahan pangan tradisional, kerajinan kuliner rumahan, dan komoditas pertanian unggulan hasil karya warga serta binaan KWT & BUMDes Masagi.',
            trailing: isDesktop
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _NavArrowButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Geser ke kiri',
                        enabled: _canScrollLeft,
                        onPressed: () => _scrollByStep(-(cardWidth + 20)),
                      ),
                      const SizedBox(width: 8),
                      _NavArrowButton(
                        icon: Icons.arrow_forward_rounded,
                        tooltip: 'Geser ke kanan',
                        enabled: _canScrollRight,
                        onPressed: () => _scrollByStep(cardWidth + 20),
                      ),
                    ],
                  )
                : null,
          ),
        ),
        const SizedBox(height: 26),

        if (_isLoading)
          const ContentContainer(
            child: LoadingStatePanel(
              label: 'Memuat katalog UMKM Desa Cibinuang dari server...',
            ),
          )
        else if (_errorMessage != null)
          ContentContainer(
            child: ApiErrorPanel(
              message: _errorMessage!,
              onRetry: _loadUmkmFromApi,
            ),
          )
        else if (_items.isEmpty)
          const ContentContainer(
            child: EmptyStatePanel(
              icon: Icons.storefront_outlined,
              title: 'Belum Ada Data Katalog UMKM',
              subtitle:
                  'Administrator desa belum menambahkan produk UMKM pada database.',
            ),
          )
        else ...[
          // Area Horizontal Scrolling terisolasi (tanpa scrollbar pengganggu & tanpa overflow halaman)
          LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth = constraints.maxWidth;
              final basePad = viewportWidth >= 1024
                  ? 36.0
                  : (viewportWidth >= 640 ? 24.0 : 16.0);
              final centeredMargin = viewportWidth > AppTheme.maxContentWidth
                  ? ((viewportWidth - AppTheme.maxContentWidth) / 2) + basePad
                  : basePad;

              return Listener(
                onPointerSignal: _handlePointerSignal,
                child: SizedBox(
                  height: trackHeight,
                  width: viewportWidth,
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      scrollbars: false,
                      dragDevices: const {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: ListView.separated(
                      controller: _scrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.symmetric(
                        horizontal: centeredMargin,
                        vertical: 10,
                      ),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 20),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return ScrollReveal(
                          delay:
                              Duration(milliseconds: 70 * (index.clamp(0, 4))),
                          direction: RevealDirection.subtleScale,
                          distance: 16,
                          child: _UmkmInteractive3DCard(
                            item: item,
                            width: cardWidth,
                            onTap: () => _showUmkmDetailDialog(context, item),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 16),

          // Indikator posisi scroll halus + petunjuk geser
          ContentContainer(
            child: Row(
              children: [
                SizedBox(
                  width: isMobile ? 110 : 160,
                  height: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: Stack(
                      children: [
                        Container(color: AppTheme.borderSubtle),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor:
                                (0.25 + (_scrollProgress * 0.75)).clamp(0.25, 1.0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              color: AppTheme.forestGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    isDesktop
                        ? 'Gunakan tombol panah, trackpad, atau tarik kartu untuk menjelajahi produk warga'
                        : 'Geser ke samping untuk melihat produk UMKM lainnya',
                    style: AppTheme.caption(size: 12, color: AppTheme.inkMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NavArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onPressed;

  const _NavArrowButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? AppTheme.white : AppTheme.cream,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          onTap: enabled ? onPressed : null,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(
                color: enabled ? AppTheme.forestGreen : AppTheme.borderSubtle,
              ),
            ),
            child: Icon(
              icon,
              size: 19,
              color: enabled ? AppTheme.forestGreen : AppTheme.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu UMKM dengan interaksi 3D perspective tilt halus mengikuti posisi kursor pada Desktop,
/// serta animasi tekan taktil ringan pada perangkat layar sentuh (Android/Tablet).
class _UmkmInteractive3DCard extends StatefulWidget {
  final UmkmProductItem item;
  final double width;
  final VoidCallback onTap;

  const _UmkmInteractive3DCard({
    required this.item,
    required this.width,
    required this.onTap,
  });

  @override
  State<_UmkmInteractive3DCard> createState() => _UmkmInteractive3DCardState();
}

class _UmkmInteractive3DCardState extends State<_UmkmInteractive3DCard> {
  bool _isHovered = false;
  bool _isPressed = false;
  Offset _normalizedPointer = Offset.zero; // rentang -1.0 .. 1.0

  void _onHoverMove(PointerHoverEvent event, Size cardSize) {
    if (cardSize.width <= 0 || cardSize.height <= 0) return;
    final nx = ((event.localPosition.dx / cardSize.width) * 2 - 1).clamp(-1.0, 1.0);
    final ny = ((event.localPosition.dy / cardSize.height) * 2 - 1).clamp(-1.0, 1.0);
    setState(() {
      _isHovered = true;
      _normalizedPointer = Offset(nx, ny);
    });
  }

  void _resetHover() {
    if (_isHovered || _normalizedPointer != Offset.zero) {
      setState(() {
        _isHovered = false;
        _normalizedPointer = Offset.zero;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = PageScrollScope.prefersReducedMotion(context);

    // Rotasi perspektif dibatasi sangat halus (~3.8 derajat maks) agar elegan & nyaman dibaca
    const maxTiltRadians = 0.068;
    final tiltX = (!reduceMotion && _isHovered)
        ? -_normalizedPointer.dy * maxTiltRadians
        : 0.0;
    final tiltY = (!reduceMotion && _isHovered)
        ? _normalizedPointer.dx * maxTiltRadians
        : 0.0;

    final scale = reduceMotion
        ? 1.0
        : (_isPressed ? 0.985 : (_isHovered ? 1.016 : 1.0));

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0011)
      ..rotateX(tiltX)
      ..rotateY(tiltY)
      ..scaleByDouble(scale, scale, 1.0, 1.0);

    return SizedBox(
      width: widget.width,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _isHovered = true),
            onHover: (e) => _onHoverMove(e, size),
            onExit: (_) => _resetHover(),
            child: GestureDetector(
              onTapDown: (_) => setState(() => _isPressed = true),
              onTapUp: (_) => setState(() => _isPressed = false),
              onTapCancel: () => setState(() => _isPressed = false),
              onTap: widget.onTap,
              child: TweenAnimationBuilder<Matrix4>(
                duration: Duration(milliseconds: _isHovered ? 110 : 260),
                curve: Curves.easeOutCubic,
                tween: Matrix4Tween(begin: Matrix4.identity(), end: matrix),
                builder: (context, animatedMatrix, child) {
                  return Transform(
                    alignment: Alignment.center,
                    transform: animatedMatrix,
                    child: child,
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: AppTheme.white,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(
                      color: _isHovered
                          ? AppTheme.forestGreen.withValues(alpha: 0.45)
                          : AppTheme.borderSubtle,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.forestGreen.withValues(
                          alpha: _isHovered ? 0.12 : 0.04,
                        ),
                        blurRadius: _isHovered ? 22 : 12,
                        offset: Offset(
                          -_normalizedPointer.dx * 4,
                          _isHovered ? 10 : 4,
                        ),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Foto Produk Utama (proporsional 16:10)
                        SizedBox(
                          height: 174,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              AnimatedScale(
                                scale: (!reduceMotion && _isHovered)
                                    ? 1.045
                                    : 1.0,
                                duration: const Duration(milliseconds: 340),
                                curve: Curves.easeOutCubic,
                                child: Image.network(
                                  widget.item.imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: AppTheme.sageGreen,
                                    child: const Center(
                                      child: Icon(
                                        Icons.storefront_outlined,
                                        color: AppTheme.forestGreen,
                                        size: 38,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 12,
                                top: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.deepForest
                                        .withValues(alpha: 0.86),
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusSm),
                                  ),
                                  child: Text(
                                    widget.item.category,
                                    style: AppTheme.label(
                                      size: 11,
                                      color: AppTheme.warmSand,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 2. Detail Produk UMKM
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.cardTitle(
                                    size: 16.5,
                                    color: AppTheme.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  widget.item.producer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.caption(
                                    size: 12,
                                    color: AppTheme.warmSandDark,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: Text(
                                    widget.item.description,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.body(
                                      size: 13.2,
                                      color: AppTheme.inkSecondary,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                const Divider(height: 18),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.verified_outlined,
                                      size: 14,
                                      color: AppTheme.forestGreen,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        widget.item.highlightInfo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.caption(
                                          size: 11.8,
                                          color: AppTheme.inkPrimary,
                                          weight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_outward_rounded,
                                      size: 15,
                                      color: _isHovered
                                          ? AppTheme.forestGreen
                                          : AppTheme.inkMuted,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
