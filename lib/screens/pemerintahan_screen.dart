import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/desa_image.dart';
import '../widgets/scroll_motion.dart';

class PemerintahanScreen extends StatefulWidget {
  const PemerintahanScreen({super.key});

  @override
  State<PemerintahanScreen> createState() => _PemerintahanScreenState();
}

class _PemerintahanScreenState extends State<PemerintahanScreen> {
  List<Map<String, dynamic>> _officials = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiService.fetchPemerintahan();
      if (!mounted) return;
      setState(() {
        _officials = data;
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
    final topList = _officials.where((e) => e['level'] == 'top').toList();
    final midList = _officials.where((e) => e['level'] == 'mid').toList();
    final subList = _officials.where((e) => e['level'] == 'sub').toList();

    return AppScaffold(
      currentRouteKey: 'pemerintahan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeaderBanner(
            category: 'Organisasi & Aparatur',
            title: 'Struktur Pemerintahan Desa',
            subtitle:
                'Susunan organisasi dan tata kerja (SOTK) Pemerintah Desa Cibinuang dalam melayani masyarakat secara profesional dan akuntabel.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: _isLoading
                  ? const LoadingStatePanel(
                      label: 'Memuat struktur aparatur desa...',
                    )
                  : _errorMessage != null
                      ? ApiErrorPanel(
                          message: _errorMessage!,
                          onRetry: _loadData,
                        )
                      : _buildHierarchyTree(
                          context,
                          topList: topList,
                          midList: midList,
                          subList: subList,
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHierarchyTree(
    BuildContext context, {
    required List<Map<String, dynamic>> topList,
    required List<Map<String, dynamic>> midList,
    required List<Map<String, dynamic>> subList,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final isMobile = maxW < 640;

        return Column(
          children: [
            // LEVEL 1: KEPALA DESA
            ...topList.map(
              (p) => ScrollReveal(
                distance: 16,
                child: _buildLeaderBadge(
                  nama: p['nama']?.toString() ?? '-',
                  jabatan: p['jabatan']?.toString() ?? '-',
                  fotoUrl: p['foto_url']?.toString(),
                  deskripsi: p['deskripsi']?.toString() ?? '',
                  isKepalaDesa: true,
                  maxWidth: isMobile ? maxW : 390,
                ),
              ),
            ),

            if (topList.isNotEmpty && midList.isNotEmpty)
              _buildConnectorStem(height: 26),

            // LEVEL 2: SEKRETARIS DESA
            ...midList.map(
              (p) => ScrollReveal(
                delay: const Duration(milliseconds: 90),
                distance: 16,
                child: _buildLeaderBadge(
                  nama: p['nama']?.toString() ?? '-',
                  jabatan: p['jabatan']?.toString() ?? '-',
                  fotoUrl: p['foto_url']?.toString(),
                  deskripsi: p['deskripsi']?.toString() ?? '',
                  isKepalaDesa: false,
                  maxWidth: isMobile ? maxW : 360,
                ),
              ),
            ),

            if (subList.isNotEmpty) ...[
              _buildConnectorStem(height: 24),
              if (!isMobile)
                Container(
                  width: (maxW * 0.72).clamp(220.0, 760.0),
                  height: 2,
                  color: AppTheme.forestGreen.withValues(alpha: 0.35),
                ),
              SizedBox(height: isMobile ? 8 : 20),

              // LEVEL 3: KEPALA URUSAN & KEPALA SEKSI
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isMobile ? 16 : 24),
                decoration: BoxDecoration(
                  color: AppTheme.sageGreen.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                  border: Border.all(color: AppTheme.sageBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      'Pelaksana Teknis & Sekretariat (Kasi dan Kaur)',
                      style: AppTheme.eyebrow(
                        size: 12.5,
                        color: AppTheme.forestGreen,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, inner) {
                        final cols = inner.maxWidth >= 900
                            ? 4
                            : (inner.maxWidth >= 520 ? 2 : 1);
                        final tileW =
                            (inner.maxWidth - ((cols - 1) * 14)) / cols;

                        return Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: subList.map((p) {
                            return SizedBox(
                              width: tileW,
                              child: _buildStaffTile(
                                nama: p['nama']?.toString() ?? '-',
                                jabatan: p['jabatan']?.toString() ?? '-',
                                fotoUrl: p['foto_url']?.toString(),
                                deskripsi: p['deskripsi']?.toString() ?? '',
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildConnectorStem({required double height}) {
    return Container(
      width: 2,
      height: height,
      color: AppTheme.forestGreen.withValues(alpha: 0.38),
    );
  }

  Widget _buildLeaderBadge({
    required String nama,
    required String jabatan,
    required bool isKepalaDesa,
    required double maxWidth,
    String? fotoUrl,
    String deskripsi = '',
  }) {
    final resolvedPhoto = ApiService.resolveImageUrl(fotoUrl);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
        decoration: BoxDecoration(
          color: isKepalaDesa ? AppTheme.forestGreen : AppTheme.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(
            color: isKepalaDesa ? AppTheme.warmSand : AppTheme.forestGreen,
            width: isKepalaDesa ? 2 : 1.4,
          ),
          boxShadow: AppTheme.softShadow(opacity: 0.08),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color:
                        isKepalaDesa ? AppTheme.warmSand : AppTheme.sageGreen,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    child: resolvedPhoto.isNotEmpty
                        ? DesaImage(
                            imageUrl: resolvedPhoto,
                            title: nama,
                            subtitle: jabatan,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusMd),
                            enableLightboxOnTap: true,
                            cacheWidth: 320,
                            fallbackIcon: isKepalaDesa
                                ? Icons.workspace_premium_outlined
                                : Icons.assignment_ind_outlined,
                          )
                        : Icon(
                            isKepalaDesa
                                ? Icons.workspace_premium_outlined
                                : Icons.assignment_ind_outlined,
                            color: isKepalaDesa
                                ? AppTheme.deepForest
                                : AppTheme.forestGreen,
                            size: 26,
                          ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        jabatan,
                        style: AppTheme.eyebrow(
                          size: 12,
                          color: isKepalaDesa
                              ? AppTheme.warmSand
                              : AppTheme.warmSandDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        nama,
                        style: AppTheme.heading(
                          size: isKepalaDesa ? 18 : 16.5,
                          color: isKepalaDesa
                              ? AppTheme.white
                              : AppTheme.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (deskripsi.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                deskripsi,
                style: AppTheme.caption(
                  size: 12.5,
                  color: isKepalaDesa
                      ? AppTheme.sageGreen.withValues(alpha: 0.88)
                      : AppTheme.inkSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStaffTile({
    required String nama,
    required String jabatan,
    String? fotoUrl,
    String deskripsi = '',
  }) {
    final resolvedPhoto = ApiService.resolveImageUrl(fotoUrl);
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 3.5,
              color: AppTheme.forestGreen,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.sageGreen,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      child: resolvedPhoto.isNotEmpty
                          ? DesaImage(
                              imageUrl: resolvedPhoto,
                              title: nama,
                              subtitle: jabatan,
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusSm),
                              enableLightboxOnTap: true,
                              cacheWidth: 280,
                              fallbackIcon: Icons.badge_outlined,
                            )
                          : const Icon(
                              Icons.badge_outlined,
                              size: 20,
                              color: AppTheme.forestGreen,
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    nama,
                    style: AppTheme.heading(size: 15, color: AppTheme.inkPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    jabatan,
                    style: AppTheme.body(
                      size: 12.8,
                      color: AppTheme.forestGreen,
                      weight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  if (deskripsi.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      deskripsi,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.caption(
                        size: 12,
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
    );
  }
}
