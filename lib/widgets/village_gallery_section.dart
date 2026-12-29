import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'desa_image.dart';
import 'scroll_motion.dart';

/// Seksi Galeri & Dokumentasi Kegiatan Desa Cibinuang di Beranda Publik.
/// Seluruh foto berasal langsung dari database `galeri_foto` yang dikelola Admin,
/// dan ketika foto diketuk akan diperbesar dalam Lightbox internal aplikasi (TIDAK membuka Chrome eksternal).
class VillageGallerySection extends StatefulWidget {
  const VillageGallerySection({super.key});

  @override
  State<VillageGallerySection> createState() => _VillageGallerySectionState();
}

class _VillageGallerySectionState extends State<VillageGallerySection> {
  String _activeCategory = 'Semua';

  @override
  void initState() {
    super.initState();
    GalleryPhotoCache.instance.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: GalleryPhotoCache.instance,
      builder: (context, _) {
        final allPhotos = GalleryPhotoCache.instance.photos
            .where((p) => p['aktif'] != 0)
            .toList();
        if (allPhotos.isEmpty) return const SizedBox.shrink();

        final categories = <String>{
          'Semua',
          ...allPhotos
              .map((p) => p['kategori']?.toString() ?? '')
              .where((s) => s.isNotEmpty),
        }.toList();

        final filtered = _activeCategory == 'Semua'
            ? allPhotos
            : allPhotos
                .where((p) => p['kategori']?.toString() == _activeCategory)
                .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeading(
              eyebrow: 'Dokumentasi Visual & Potensi Wilayah',
              title: 'Galeri Desa Cibinuang',
              subtitle:
                  'Ketuk foto untuk memperbesar dokumentasi kegiatan pemerintahan, pelayanan warga, infrastruktur, dan lingkungan Desa Cibinuang langsung di dalam aplikasi.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((cat) {
                final selected = _activeCategory == cat;
                return InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  onTap: () => setState(() => _activeCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.forestGreen : AppTheme.white,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      border: Border.all(
                        color: selected
                            ? AppTheme.forestGreen
                            : AppTheme.borderSubtle,
                      ),
                    ),
                    child: Text(
                      cat,
                      style: AppTheme.label(
                        size: 12,
                        color: selected ? AppTheme.white : AppTheme.inkPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            LayoutBuilder(
              builder: (context, constraints) {
                final maxW = constraints.maxWidth;
                final cols = maxW >= 900 ? 3 : (maxW >= 560 ? 2 : 1);
                final tileW = (maxW - ((cols - 1) * 18)) / cols;

                return Wrap(
                  spacing: 18,
                  runSpacing: 18,
                  children: List.generate(filtered.take(6).length, (i) {
                    final item = filtered[i];
                    final judul = item['judul']?.toString() ?? '-';
                    final deskripsi = item['deskripsi']?.toString() ?? '';
                    final kategori = item['kategori']?.toString() ?? 'Galeri';
                    final fotoUrl = item['foto_url']?.toString() ?? '';

                    return SizedBox(
                      width: tileW,
                      child: ScrollReveal(
                        delay: Duration(milliseconds: 55 * i),
                        distance: 16,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.white,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMd),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMd),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  height: 190,
                                  width: double.infinity,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      DesaImage(
                                        imageUrl: fotoUrl,
                                        title: judul,
                                        subtitle: deskripsi,
                                        enableLightboxOnTap: true,
                                        cacheWidth: 800,
                                      ),
                                      Positioned(
                                        left: 10,
                                        top: 10,
                                        child: IgnorePointer(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 9, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppTheme.deepForest
                                                  .withValues(alpha: 0.84),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusSm),
                                            ),
                                            child: Text(
                                              kategori,
                                              style: AppTheme.label(
                                                size: 10.5,
                                                color: AppTheme.warmSand,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 10,
                                        bottom: 10,
                                        child: IgnorePointer(
                                          child: Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: AppTheme.deepForest
                                                  .withValues(alpha: 0.72),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusSm),
                                            ),
                                            child: const Icon(
                                              Icons.zoom_out_map_rounded,
                                              size: 15,
                                              color: AppTheme.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(15),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        judul,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.cardTitle(
                                          size: 15.5,
                                          color: AppTheme.inkPrimary,
                                        ),
                                      ),
                                      if (deskripsi.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          deskripsi,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.body(
                                            size: 13,
                                            color: AppTheme.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
