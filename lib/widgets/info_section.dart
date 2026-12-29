import 'package:flutter/material.dart';
import '../screens/berita_screen.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'desa_image.dart';
import 'page_transitions.dart';
import 'scroll_motion.dart';

/// Seksi Berita Terbaru Beranda dengan komposisi editorial asimetris:
/// 1 Berita Utama Sorotan (kiri) + Daftar Berita Ringkas tanpa pengulangan kartu seragam (kanan).
class InfoSection extends StatefulWidget {
  const InfoSection({super.key});

  static void showBeritaDetailDialog(
    BuildContext context, {
    required String judul,
    required String tanggal,
    required String isiLengkap,
  }) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.sageGreen,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 12, color: AppTheme.forestGreen),
                    const SizedBox(width: 6),
                    Text(
                      tanggal,
                      style: AppTheme.label(
                        size: 11.5,
                        color: AppTheme.forestGreen,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                judul,
                style: AppTheme.cardTitle(size: 20, color: AppTheme.inkPrimary),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(height: 20),
                  Text(
                    isiLengkap,
                    style: AppTheme.body(
                      size: 14.8,
                      color: AppTheme.inkPrimary,
                      height: 1.75,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              style: AppTheme.primaryButtonStyle(),
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup Warta'),
            ),
          ],
        );
      },
    );
  }

  @override
  State<InfoSection> createState() => _InfoSectionState();
}

class _InfoSectionState extends State<InfoSection> {
  List<Map<String, dynamic>> _beritaList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBerita();
  }

  Future<void> _loadBerita() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchBerita(limit: 4);
      if (!mounted) return;
      setState(() {
        _beritaList = data;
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
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScrollReveal(
          distance: 16,
          child: SectionHeading(
            eyebrow: 'Warta & Pengumuman Desa',
            title: 'Kabar Terbaru Desa Cibinuang',
            subtitle:
                'Perkembangan kegiatan pemerintahan, penyaluran program warga, dan pembangunan infrastruktur terkini.',
            trailing: OutlinedButton.icon(
              style: AppTheme.secondaryOutlineStyle(),
              onPressed: () {
                Navigator.push(context, smoothPageRoute(const BeritaScreen()));
              },
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: const Text('Semua Berita'),
            ),
          ),
        ),
        const SizedBox(height: 28),
        if (_isLoading)
          const LoadingStatePanel(label: 'Memuat kabar desa terbaru...')
        else if (_errorMessage != null)
          ApiErrorPanel(message: _errorMessage!, onRetry: _loadBerita)
        else if (_beritaList.isEmpty)
          const EmptyStatePanel(
            icon: Icons.newspaper_outlined,
            title: 'Belum ada berita terbaru',
            subtitle:
                'Pengumuman dan kabar kegiatan Pemerintah Desa Cibinuang akan ditampilkan di bagian ini.',
          )
        else
          _buildEditorialLayout(context, isDesktop),
      ],
    );
  }

  Widget _buildEditorialLayout(BuildContext context, bool isDesktop) {
    final featured = _beritaList.first;
    final secondary = _beritaList.skip(1).toList();

    final featuredWidget = ScrollReveal(
      direction: RevealDirection.up,
      distance: 20,
      child: _buildFeaturedArticle(context, featured),
    );
    final listWidget = secondary.isEmpty
        ? const SizedBox.shrink()
        : ScrollReveal(
            delay: const Duration(milliseconds: 110),
            direction:
                isDesktop ? RevealDirection.right : RevealDirection.up,
            distance: 18,
            child: _buildSecondaryDigest(context, secondary),
          );

    if (!isDesktop || secondary.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          featuredWidget,
          if (secondary.isNotEmpty) ...[
            const SizedBox(height: 24),
            listWidget,
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 6, child: featuredWidget),
        const SizedBox(width: 28),
        Expanded(flex: 5, child: listWidget),
      ],
    );
  }

  Widget _buildFeaturedArticle(
    BuildContext context,
    Map<String, dynamic> item,
  ) {
    final title = item['judul']?.toString() ?? '-';
    final date = item['tanggal']?.toString() ?? '-';
    final snippet = item['snippet']?.toString() ?? '';
    final fullStory = item['isi_lengkap']?.toString() ?? '';
    final customGambar = ApiService.resolveImageUrl(item['gambar_url']?.toString());

    return Material(
      color: AppTheme.white,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: () => InfoSection.showBeritaDetailDialog(
          context,
          judul: title,
          tanggal: date,
          isiLengkap: fullStory,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppTheme.radiusMd),
                ),
                child: Stack(
                  children: [
                    SizedBox(
                      height: 224,
                      width: double.infinity,
                      child: ListenableBuilder(
                        listenable: GalleryPhotoCache.instance,
                        builder: (context, _) {
                          final fallbackBerita = GalleryPhotoCache.instance
                              .resolvePlacementUrl(
                                  'berita_utama', AppTheme.communityPhotoUrl);
                          return DesaImage(
                            imageUrl: customGambar.isNotEmpty
                                ? customGambar
                                : fallbackBerita,
                            fit: BoxFit.cover,
                            cacheWidth: 1000,
                          );
                        },
                      ),
                    ),
                    Positioned(
                      left: 16,
                      top: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppTheme.forestGreen,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Text(
                          'Sorotan Utama',
                          style: AppTheme.label(
                            size: 11,
                            color: AppTheme.warmSand,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.event_outlined,
                            size: 14, color: AppTheme.inkMuted),
                        const SizedBox(width: 6),
                        Text(
                          date,
                          style: AppTheme.caption(
                            size: 12.5,
                            color: AppTheme.inkMuted,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: AppTheme.cardTitle(
                        size: 20.5,
                        color: AppTheme.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      snippet.isNotEmpty ? snippet : fullStory,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.body(
                        size: 14.2,
                        color: AppTheme.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Baca berita lengkap',
                          style: AppTheme.label(
                            size: 13,
                            color: AppTheme.forestGreen,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: AppTheme.forestGreen,
                        ),
                      ],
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

  /// Daftar berita editorial bertingkat dengan garis pemisah (bukan tumpukan kartu seragam).
  Widget _buildSecondaryDigest(
    BuildContext context,
    List<Map<String, dynamic>> items,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kabar Terkini Lainnya',
            style: AppTheme.eyebrow(
              size: 12,
              color: AppTheme.warmSandDark,
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 24),
            _buildDigestRow(context, items[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildDigestRow(BuildContext context, Map<String, dynamic> item) {
    final title = item['judul']?.toString() ?? '-';
    final date = item['tanggal']?.toString() ?? '-';
    final snippet = item['snippet']?.toString() ?? '';
    final fullStory = item['isi_lengkap']?.toString() ?? '';

    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      onTap: () => InfoSection.showBeritaDetailDialog(
        context,
        judul: title,
        tanggal: date,
        isiLengkap: fullStory,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              date,
              style: AppTheme.caption(
                size: 12,
                color: AppTheme.inkMuted,
                weight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: AppTheme.cardTitle(
                size: 16,
                color: AppTheme.inkPrimary,
              ),
            ),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                snippet,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(size: 13.3, color: AppTheme.inkSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
