import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/page_transitions.dart';
import '../widgets/scroll_motion.dart';
import 'lembaga_detail_screen.dart';

class LembagaDesaScreen extends StatefulWidget {
  const LembagaDesaScreen({super.key});

  @override
  State<LembagaDesaScreen> createState() => _LembagaDesaScreenState();
}

class _LembagaDesaScreenState extends State<LembagaDesaScreen> {
  List<Map<String, dynamic>> _lembagaList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLembaga();
  }

  Future<void> _loadLembaga() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchLembaga();
      if (!mounted) return;
      setState(() {
        _lembagaList = data;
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

  IconData _iconForLembaga(String nama) {
    final lower = nama.toLowerCase();
    if (lower.contains('pkk')) return Icons.family_restroom_outlined;
    if (lower.contains('linmas')) return Icons.shield_outlined;
    if (lower.contains('karang taruna')) return Icons.emoji_events_outlined;
    if (lower.contains('bumdes')) return Icons.storefront_outlined;
    return Icons.diversity_3_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      currentRouteKey: 'lembaga',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeaderBanner(
            category: 'Mitra & Partisipasi Masyarakat',
            title: 'Lembaga Kemasyarakatan Desa',
            subtitle:
                'Wadah resmi partisipasi warga, pemberdayaan keluarga, kepemudaan, ketertiban lingkungan, dan penggerak ekonomi Desa Cibinuang.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: _isLoading
                  ? const LoadingStatePanel(label: 'Memuat daftar lembaga desa...')
                  : _errorMessage != null
                      ? ApiErrorPanel(
                          message: _errorMessage!,
                          onRetry: _loadLembaga,
                        )
                      : _lembagaList.isEmpty
                          ? const EmptyStatePanel(
                              icon: Icons.groups_2_outlined,
                              title: 'Belum Ada Data Lembaga',
                              subtitle:
                                  'Daftar lembaga kemasyarakatan Desa Cibinuang belum tersedia.',
                            )
                          : _buildDirectoryList(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectoryList(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        children: [
          for (int i = 0; i < _lembagaList.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ScrollReveal(
              delay: Duration(milliseconds: 55 * i),
              distance: 14,
              child: _buildDirectoryRow(
                context,
                index: i + 1,
                item: _lembagaList[i],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDirectoryRow(
    BuildContext context, {
    required int index,
    required Map<String, dynamic> item,
  }) {
    final nama = item['nama']?.toString() ?? '-';
    final pimpinan = item['pimpinan']?.toString() ?? '-';
    final deskripsi = item['deskripsi']?.toString() ?? '-';
    final pengurusRaw = item['pengurus'];
    final pengurus = pengurusRaw is List
        ? pengurusRaw
            .map((e) => Map<String, String>.from(
                  (e as Map)
                      .map((k, v) => MapEntry(k.toString(), v.toString())),
                ))
            .toList()
        : <Map<String, String>>[];

    final isMobile = MediaQuery.of(context).size.width < 680;

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          smoothPageRoute(
            LembagaDetailScreen(
              namaLembaga: nama,
              pimpinan: pimpinan,
              deskripsi: deskripsi,
              pengurus: pengurus,
            ),
          ),
        );
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 18 : 26,
          vertical: isMobile ? 18 : 24,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.sageGreen,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Icon(
                _iconForLembaga(nama),
                color: AppTheme.forestGreen,
                size: 24,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '0$index',
                        style: AppTheme.label(
                          size: 12,
                          color: AppTheme.warmSandDark,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        nama,
                        style: AppTheme.heading(
                          size: 17.5,
                          color: AppTheme.forestGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.person_outline_rounded,
                          size: 15, color: AppTheme.inkMuted),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Ketua / Pimpinan: $pimpinan',
                          style: AppTheme.body(
                            size: 13,
                            color: AppTheme.inkPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    deskripsi,
                    style: AppTheme.body(
                      size: 13.8,
                      color: AppTheme.inkSecondary,
                      height: 1.55,
                    ),
                  ),
                  if (isMobile) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Lihat Struktur Pengurus',
                            style: AppTheme.label(
                              size: 12.5,
                              color: AppTheme.forestGreen,
                              letterSpacing: 0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_rounded,
                            size: 15, color: AppTheme.forestGreen),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!isMobile) ...[
              const SizedBox(width: 20),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Detail & Pengurus',
                      style: AppTheme.label(
                        size: 12,
                        color: AppTheme.forestGreen,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded,
                        size: 15, color: AppTheme.forestGreen),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
