import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Komponen penampil gambar internal Desa Cibinuang dengan:
/// - In-memory decode & ukuran cache proporsional (`cacheWidth`) agar hemat kuota & cepat di Mobile/Web
/// - Loading state halus & error fallback
/// - Ketuk untuk memperbesar (zoom/pan InteractiveViewer) DI DALAM APLIKASI tanpa pernah membuka Chrome eksternal!
class DesaImage extends StatelessWidget {
  final String? imageUrl;
  final String? title;
  final String? subtitle;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final bool enableLightboxOnTap;
  final IconData fallbackIcon;
  final int? cacheWidth;

  const DesaImage({
    super.key,
    required this.imageUrl,
    this.title,
    this.subtitle,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.enableLightboxOnTap = false,
    this.fallbackIcon = Icons.image_outlined,
    this.cacheWidth,
  });

  static void showLightbox(
    BuildContext context, {
    required String imageUrl,
    String? title,
    String? subtitle,
  }) {
    final resolved = ApiService.resolveImageUrl(imageUrl);
    if (resolved.isEmpty) return;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960, maxHeight: 760),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            child: Container(
              color: AppTheme.deepForest,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    color: AppTheme.forestGreen,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title?.trim().isNotEmpty == true
                                    ? title!
                                    : 'Pratinjau Dokumentasi Desa Cibinuang',
                                style: AppTheme.cardTitle(
                                    size: 16, color: AppTheme.white),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (subtitle != null &&
                                  subtitle.trim().isNotEmpty)
                                Text(
                                  subtitle,
                                  style: AppTheme.caption(
                                    size: 12,
                                    color: AppTheme.sageGreen,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup Pratinjau',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded,
                              color: AppTheme.white),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: Image.network(
                        resolved,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const SizedBox(
                            height: 280,
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppTheme.warmSand,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (_, __, ___) => SizedBox(
                          height: 260,
                          child: Center(
                            child: Text(
                              'Gambar tidak dapat dimuat.',
                              style: AppTheme.body(color: AppTheme.sageGreen),
                            ),
                          ),
                        ),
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
  }

  @override
  Widget build(BuildContext context) {
    final resolved = ApiService.resolveImageUrl(imageUrl);
    Widget content;

    if (resolved.isEmpty) {
      content = _buildFallback();
    } else {
      content = Image.network(
        resolved,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: width,
            height: height,
            color: AppTheme.sageGreen.withValues(alpha: 0.55),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.forestGreen,
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }

    if (borderRadius != null) {
      content = ClipRRect(borderRadius: borderRadius!, child: content);
    }

    if (enableLightboxOnTap && resolved.isNotEmpty) {
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => showLightbox(
            context,
            imageUrl: resolved,
            title: title,
            subtitle: subtitle,
          ),
          child: content,
        ),
      );
    }

    return content;
  }

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      color: AppTheme.sageGreen,
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        color: AppTheme.forestGreen,
        size: 34,
      ),
    );
  }
}

/// Cache global foto dinamis yang dikelola dari menu "Manajemen Foto / Galeri Desa" di Admin
/// sehingga foto Hero, Profil Desa, Berita Utama, dan Galeri langsung ter-update tanpa ubah kode!
class GalleryPhotoCache extends ChangeNotifier {
  static final GalleryPhotoCache instance = GalleryPhotoCache._();
  GalleryPhotoCache._();

  List<Map<String, dynamic>> _photos = [];
  bool _loaded = false;
  bool _loading = false;

  List<Map<String, dynamic>> get photos => _photos;
  bool get isLoaded => _loaded;

  Future<void> ensureLoaded({bool forceRefresh = false}) async {
    if (_loading) return;
    if (_loaded && !forceRefresh) return;
    _loading = true;
    try {
      final rows = await ApiService.fetchGaleri();
      _photos = rows;
      _loaded = true;
      notifyListeners();
    } catch (_) {
      // Gunakan fallback URL aman jika offline
    } finally {
      _loading = false;
    }
  }

  String resolvePlacementUrl(String penempatan, String defaultUrl) {
    for (final p in _photos) {
      if (p['penempatan']?.toString() == penempatan && p['aktif'] != 0) {
        final u = ApiService.resolveImageUrl(p['foto_url']?.toString());
        if (u.isNotEmpty) return u;
      }
    }
    return defaultUrl;
  }
}
