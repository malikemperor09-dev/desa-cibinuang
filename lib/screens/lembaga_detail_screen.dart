import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/common_widgets.dart';
import '../widgets/scroll_motion.dart';

class LembagaDetailScreen extends StatelessWidget {
  final String namaLembaga;
  final String pimpinan;
  final String deskripsi;
  final List<Map<String, String>> pengurus;

  const LembagaDetailScreen({
    super.key,
    required this.namaLembaga,
    required this.pimpinan,
    required this.deskripsi,
    this.pengurus = const [],
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 860;

    final strukturPengurus = pengurus.isNotEmpty
        ? pengurus
        : [
            {'jabatan': 'Ketua / Pimpinan', 'nama': pimpinan},
            {
              'jabatan': 'Sekretaris',
              'nama': 'Tim Administrasi & Kesekretariatan'
            },
            {'jabatan': 'Bendahara', 'nama': 'Pengelolaan Keuangan & Anggaran'},
            {
              'jabatan': 'Seksi / Bidang Operasional',
              'nama': 'Koordinasi Program Kerja Desa'
            },
          ];

    final overviewPane = Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Peran & Deskripsi Lembaga',
            style: AppTheme.eyebrow(
              size: 12,
              color: AppTheme.warmSandDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            deskripsi,
            style: AppTheme.body(
              size: 15,
              color: AppTheme.inkPrimary,
              height: 1.75,
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.sageGreen,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              border: Border.all(color: AppTheme.sageBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_outlined,
                    color: AppTheme.forestGreen, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Terdaftar sebagai mitra resmi Pemerintah Desa Cibinuang dalam pelaksanaan pemberdayaan dan pelayanan warga.',
                    style: AppTheme.body(
                      size: 13,
                      color: AppTheme.forestGreen,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final structurePane = Container(
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: const BoxDecoration(
              color: AppTheme.forestGreen,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppTheme.radiusMd),
              ),
            ),
            child: Text(
              'Susunan Pengurus Lembaga',
              style: AppTheme.heading(size: 16.5, color: AppTheme.white),
            ),
          ),
          for (int i = 0; i < strukturPengurus.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? AppTheme.warmSandLight : AppTheme.cream,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Icon(
                      i == 0
                          ? Icons.workspace_premium_outlined
                          : Icons.person_outline_rounded,
                      size: 18,
                      color: i == 0
                          ? AppTheme.warmSandDark
                          : AppTheme.forestGreen,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strukturPengurus[i]['jabatan'] ?? '-',
                          style: AppTheme.label(
                            size: 11.5,
                            color: AppTheme.inkMuted,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          strukturPengurus[i]['nama'] ?? '-',
                          style: AppTheme.heading(
                            size: 15,
                            color: AppTheme.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    return AppScaffold(
      currentRouteKey: 'lembaga',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeaderBanner(
            category: 'Profil Lembaga Kemasyarakatan',
            title: namaLembaga,
            subtitle: 'Ketua / Pimpinan: $pimpinan',
            actions: [
              OutlinedButton.icon(
                style: AppTheme.secondaryOutlineStyle(
                  borderColor: AppTheme.warmSand,
                  foregroundColor: AppTheme.white,
                ),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: const Text('Kembali ke Daftar Lembaga'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 42),
            child: ContentContainer(
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 5,
                          child: ScrollReveal(distance: 16, child: overviewPane),
                        ),
                        const SizedBox(width: 28),
                        Expanded(
                          flex: 6,
                          child: ScrollReveal(
                            delay: const Duration(milliseconds: 90),
                            distance: 16,
                            child: structurePane,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        ScrollReveal(distance: 16, child: overviewPane),
                        const SizedBox(height: 24),
                        ScrollReveal(distance: 16, child: structurePane),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
