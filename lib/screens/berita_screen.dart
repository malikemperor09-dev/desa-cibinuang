import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/desa_image.dart';
import '../widgets/info_section.dart';
import '../widgets/scroll_motion.dart';

class BeritaScreen extends StatefulWidget {
  const BeritaScreen({super.key});

  @override
  State<BeritaScreen> createState() => _BeritaScreenState();
}

class _BeritaScreenState extends State<BeritaScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _beritaList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBerita();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBerita({String? query}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchBerita(query: query);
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
    final isDesktop = width >= 880;

    return AppScaffold(
      currentRouteKey: 'berita',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeaderBanner(
            category: 'Publikasi & Transparansi Informasi',
            title: 'Kabar & Berita Desa Cibinuang',
            subtitle:
                'Ikuti perkembangan kegiatan warga, penyaluran program desa, pembangunan infrastruktur, dan pengumuman resmi pemerintah desa.',
            trailingInfo: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.white,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 8),
                  const Icon(Icons.search_rounded,
                      color: AppTheme.forestGreen, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onSubmitted: (val) => _loadBerita(query: val),
                      style:
                          AppTheme.body(size: 13.5, color: AppTheme.inkPrimary),
                      decoration: InputDecoration(
                        hintText: 'Cari judul atau topik berita...',
                        hintStyle:
                            AppTheme.body(size: 13, color: AppTheme.inkMuted),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        _loadBerita();
                      },
                      icon: const Icon(Icons.close_rounded,
                          size: 17, color: AppTheme.inkMuted),
                    ),
                  ElevatedButton(
                    style: AppTheme.primaryButtonStyle(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                    onPressed: () =>
                        _loadBerita(query: _searchController.text),
                    child: const Text('Cari'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: _isLoading
                  ? const LoadingStatePanel(label: 'Memuat daftar berita desa...')
                  : _errorMessage != null
                      ? ApiErrorPanel(
                          message: _errorMessage!,
                          onRetry: () =>
                              _loadBerita(query: _searchController.text),
                        )
                      : _beritaList.isEmpty
                          ? EmptyStatePanel(
                              icon: Icons.newspaper_outlined,
                              title: 'Berita Tidak Ditemukan',
                              subtitle: _searchController.text.trim().isNotEmpty
                                  ? 'Tidak ada berita yang cocok dengan kata kunci "${_searchController.text.trim()}".'
                                  : 'Belum ada berita desa yang dipublikasikan.',
                              action: _searchController.text.trim().isNotEmpty
                                  ? OutlinedButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        _loadBerita();
                                      },
                                      child: const Text('Tampilkan Semua Berita'),
                                    )
                                  : null,
                            )
                          : _buildNewsLayout(context, isDesktop),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewsLayout(BuildContext context, bool isDesktop) {
    final lead = _beritaList.first;
    final rest = _beritaList.skip(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Artikel Utama (Hero Editorial)
        ScrollReveal(
          distance: 18,
          child: _buildLeadStory(context, lead, isDesktop),
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 36),
          const ScrollReveal(
            distance: 14,
            child: SectionHeading(
              eyebrow: 'Indeks Publikasi',
              title: 'Kabar Desa Lainnya',
            ),
          ),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              children: [
                for (int i = 0; i < rest.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ScrollReveal(
                    delay: Duration(milliseconds: 50 * i),
                    distance: 14,
                    child: _buildArticleRow(context, rest[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLeadStory(
    BuildContext context,
    Map<String, dynamic> item,
    bool isDesktop,
  ) {
    final title = item['judul']?.toString() ?? '-';
    final date = item['tanggal']?.toString() ?? '-';
    final snippet = item['snippet']?.toString() ?? '';
    final fullStory = item['isi_lengkap']?.toString() ?? '';
    final customGambar = ApiService.resolveImageUrl(item['gambar_url']?.toString());

    final imageWidget = ClipRRect(
      borderRadius: isDesktop
          ? const BorderRadius.horizontal(
              left: Radius.circular(AppTheme.radiusMd),
            )
          : const BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusMd),
            ),
      child: SizedBox(
        height: isDesktop ? 290 : 200,
        width: double.infinity,
        child: ListenableBuilder(
          listenable: GalleryPhotoCache.instance,
          builder: (context, _) {
            final fallbackUrl = GalleryPhotoCache.instance.resolvePlacementUrl(
              'berita_utama',
              AppTheme.communityPhotoUrl,
            );
            return DesaImage(
              imageUrl: customGambar.isNotEmpty ? customGambar : fallbackUrl,
              title: title,
              subtitle: date,
              enableLightboxOnTap: true,
              fit: BoxFit.cover,
              cacheWidth: 1000,
            );
          },
        ),
      ),
    );

    final contentWidget = Padding(
      padding: EdgeInsets.all(isDesktop ? 28 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.forestGreen,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: Text(
                  'Berita Terbaru',
                  style: AppTheme.label(
                    size: 11,
                    color: AppTheme.warmSand,
                  ),
                ),
              ),
              Text(
                date,
                style: AppTheme.body(
                  size: 12.5,
                  color: AppTheme.inkMuted,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: AppTheme.heading(
              size: isDesktop ? 24 : 20,
              color: AppTheme.inkPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            snippet.isNotEmpty ? snippet : fullStory,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.body(
              size: 14.5,
              color: AppTheme.inkSecondary,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: AppTheme.primaryButtonStyle(),
            onPressed: () => InfoSection.showBeritaDetailDialog(
              context,
              judul: title,
              tanggal: date,
              isiLengkap: fullStory,
            ),
            icon: const Icon(Icons.menu_book_outlined, size: 17),
            label: const Text('Baca Selengkapnya'),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: isDesktop
          ? Row(
              children: [
                Expanded(flex: 5, child: imageWidget),
                Expanded(flex: 7, child: contentWidget),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                imageWidget,
                contentWidget,
              ],
            ),
    );
  }

  Widget _buildArticleRow(BuildContext context, Map<String, dynamic> item) {
    final title = item['judul']?.toString() ?? '-';
    final date = item['tanggal']?.toString() ?? '-';
    final snippet = item['snippet']?.toString() ?? '';
    final fullStory = item['isi_lengkap']?.toString() ?? '';
    final isMobile = MediaQuery.of(context).size.width < 640;

    return InkWell(
      onTap: () => InfoSection.showBeritaDetailDialog(
        context,
        judul: title,
        tanggal: date,
        isiLengkap: fullStory,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 18 : 26,
          vertical: 20,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMobile) ...[
              SizedBox(
                width: 140,
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    date,
                    style: AppTheme.label(
                      size: 12,
                      color: AppTheme.warmSandDark,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isMobile) ...[
                    Text(
                      date,
                      style: AppTheme.label(
                        size: 11.5,
                        color: AppTheme.warmSandDark,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    title,
                    style: AppTheme.heading(
                      size: 17.5,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                  if (snippet.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      snippet,
                      style: AppTheme.body(
                        size: 13.8,
                        color: AppTheme.inkSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 14),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Icon(
                Icons.arrow_outward_rounded,
                size: 18,
                color: AppTheme.forestGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
