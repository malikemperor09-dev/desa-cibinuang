import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/desa_image.dart';
import '../widgets/scroll_motion.dart';

class ProfilDesaScreen extends StatefulWidget {
  const ProfilDesaScreen({super.key});

  @override
  State<ProfilDesaScreen> createState() => _ProfilDesaScreenState();
}

class _ProfilDesaScreenState extends State<ProfilDesaScreen> {
  Map<String, dynamic>? _profil;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    GalleryPhotoCache.instance.ensureLoaded();
    _loadProfil();
  }

  Future<void> _loadProfil() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchProfil();
      if (!mounted) return;
      setState(() {
        _profil = data;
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

  IconData _iconFromKey(String? key) {
    switch (key) {
      case 'people':
        return Icons.groups_2_outlined;
      case 'landscape':
        return Icons.terrain_outlined;
      case 'home':
        return Icons.cottage_outlined;
      case 'local_library':
        return Icons.insights_rounded;
      case 'home_work':
        return Icons.holiday_village_outlined;
      case 'nature_people':
        return Icons.account_tree_outlined;
      default:
        return Icons.analytics_outlined;
    }
  }

  List<String> _parseMisiLines(String raw) {
    return raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .map((line) => line.replaceFirst(RegExp(r'^\d+[\.\)]\s*'), ''))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 920;

    return AppScaffold(
      currentRouteKey: 'profil',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeaderBanner(
            category: 'Profil Wilayah & Identitas Desa',
            title: 'Profil Desa Cibinuang',
            subtitle:
                'Mengenal akar sejarah, arah pembangunan, visi misi pemerintahan, dan potret demografi warga Desa Cibinuang, Kecamatan Kuningan.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: _isLoading
                  ? const LoadingStatePanel(label: 'Memuat profil desa...')
                  : _errorMessage != null
                      ? ApiErrorPanel(
                          message: _errorMessage!,
                          onRetry: _loadProfil,
                        )
                      : _buildProfilBody(context, isDesktop),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilBody(BuildContext context, bool isDesktop) {
    final sejarah = _profil?['sejarah']?.toString() ?? '-';
    final visi = _profil?['visi']?.toString() ?? '-';
    final misiRaw = _profil?['misi']?.toString() ?? '';
    final misiItems = _parseMisiLines(misiRaw);
    final stats = ((_profil?['statistik'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final sejarahSection = Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            eyebrow: 'Asal Usul & Karakter Wilayah',
            title: 'Sejarah Desa Cibinuang',
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            child: SizedBox(
              height: 220,
              width: double.infinity,
              child: ListenableBuilder(
                listenable: GalleryPhotoCache.instance,
                builder: (context, _) {
                  final url = GalleryPhotoCache.instance.resolvePlacementUrl(
                    'profil',
                    AppTheme.paddyFieldPhotoUrl,
                  );
                  return DesaImage(
                    imageUrl: url,
                    title: 'Profil & Sejarah Desa Cibinuang',
                    enableLightboxOnTap: true,
                    fit: BoxFit.cover,
                    cacheWidth: 1100,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            sejarah,
            style: AppTheme.body(
              size: 15,
              color: AppTheme.inkPrimary,
              height: 1.8,
            ),
          ),
        ],
      ),
    );

    final identitySidebar = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.sageGreen,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.sageBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Identitas Administratif',
            style: AppTheme.eyebrow(
              size: 12,
              color: AppTheme.forestGreen,
            ),
          ),
          const SizedBox(height: 14),
          _factRow('Nama Desa', _profil?['nama_desa']?.toString() ?? 'Desa Cibinuang'),
          const Divider(height: 20),
          _factRow('Kecamatan', _profil?['kecamatan']?.toString() ?? 'Kecamatan Kuningan'),
          const Divider(height: 20),
          _factRow('Kabupaten', _profil?['kabupaten']?.toString() ?? 'Kabupaten Kuningan'),
          const Divider(height: 20),
          _factRow('Provinsi', _profil?['provinsi']?.toString() ?? 'Jawa Barat'),
          const Divider(height: 20),
          _factRow('Alamat Kantor', _profil?['alamat']?.toString() ?? 'Balai Desa Cibinuang'),
          const Divider(height: 20),
          _factRow('Kontak Resmi',
              '${_profil?['telepon'] ?? '(0232) 123456'}\n${_profil?['email'] ?? 'pemdes@cibinuang.desa.id'}'),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Baris 1: Sejarah Editorial + Sidebar Identitas Administratif
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 7,
                child: ScrollReveal(distance: 18, child: sejarahSection),
              ),
              const SizedBox(width: 28),
              Expanded(
                flex: 4,
                child: ScrollReveal(
                  delay: const Duration(milliseconds: 100),
                  distance: 18,
                  child: identitySidebar,
                ),
              ),
            ],
          )
        else ...[
          ScrollReveal(distance: 18, child: sejarahSection),
          const SizedBox(height: 24),
          ScrollReveal(distance: 18, child: identitySidebar),
        ],

        const SizedBox(height: 36),

        // Baris 2: Kutipan Visi + Daftar Misi Bernomor
        ScrollReveal(
          distance: 20,
          child: Container(
            padding: EdgeInsets.all(isDesktop ? 32 : 22),
            decoration: BoxDecoration(
              color: AppTheme.forestGreen,
              borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Visi Pemerintah Desa Cibinuang',
                  style: AppTheme.eyebrow(
                    size: 12,
                    color: AppTheme.warmSand,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '“$visi”',
                  style: AppTheme.heading(
                    size: isDesktop ? 23 : 19.5,
                    color: AppTheme.white,
                    height: 1.42,
                    weight: FontWeight.w600,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: Divider(color: AppTheme.pineMuted, height: 1),
                ),
                Text(
                  'Misi Pembangunan & Pelayanan',
                  style: AppTheme.eyebrow(
                    size: 12,
                    color: AppTheme.warmSand,
                  ),
                ),
              const SizedBox(height: 16),
              if (misiItems.isEmpty)
                Text(
                  misiRaw.isEmpty ? '-' : misiRaw,
                  style: AppTheme.body(color: AppTheme.sageGreen),
                )
              else
                ...List.generate(misiItems.length, (index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.warmSand,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusSm),
                          ),
                          child: Text(
                            '${index + 1}',
                            style: AppTheme.label(
                              size: 12,
                              color: AppTheme.deepForest,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              misiItems[index],
                              style: AppTheme.body(
                                size: 14.5,
                                color: AppTheme.cream,
                                height: 1.55,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),

        const SizedBox(height: 40),

        // Baris 3: Statistik & Demografi Desa
        const SectionHeading(
          eyebrow: 'Data Pokok Wilayah',
          title: 'Statistik & Demografi Desa',
          subtitle:
              'Ringkasan data kependudukan, kewilayahan, dan kelembagaan rukun warga Desa Cibinuang.',
        ),
        const SizedBox(height: 22),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final cols = w >= 900 ? 3 : (w >= 540 ? 2 : 1);
            final itemW = (w - ((cols - 1) * 16)) / cols;

            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: stats.map((map) {
                return Container(
                  width: itemW,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.white,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppTheme.sageGreen,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusMd),
                        ),
                        child: Icon(
                          _iconFromKey(map['icon']?.toString()),
                          color: AppTheme.forestGreen,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              map['value']?.toString() ?? '-',
                              style: AppTheme.heading(
                                size: 20,
                                color: AppTheme.forestGreen,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              map['label']?.toString() ?? '-',
                              style: AppTheme.body(
                                size: 13,
                                color: AppTheme.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _factRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.body(size: 12, color: AppTheme.inkMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTheme.heading(
            size: 14,
            color: AppTheme.inkPrimary,
            weight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
