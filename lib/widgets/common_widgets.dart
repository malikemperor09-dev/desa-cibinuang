import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'scroll_motion.dart';

/// Pembungkus konten responsif dengan batas lebar konsisten.
class ContentContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ContentContainer({
    super.key,
    required this.child,
    this.maxWidth = AppTheme.maxContentWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final horizontal = width >= 1024 ? 36.0 : (width >= 640 ? 24.0 : 16.0);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ?? EdgeInsets.symmetric(horizontal: horizontal),
          child: child,
        ),
      ),
    );
  }
}

/// Banner tajuk halaman internal bergaya portal pemerintahan modern & natural.
/// Menggunakan tipografi Title Case yang tenang (tanpa ALL-CAPS berlebihan) serta efek parallax halus.
class PageHeaderBanner extends StatelessWidget {
  final String category;
  final String title;
  final String subtitle;
  final List<Widget> actions;
  final Widget? trailingInfo;

  const PageHeaderBanner({
    super.key,
    required this.category,
    required this.title,
    required this.subtitle,
    this.actions = const [],
    this.trailingInfo,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 720;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppTheme.forestGreen,
        border: Border(
          bottom: BorderSide(color: AppTheme.warmSand, width: 2.5),
        ),
      ),
      child: ClipRect(
        child: Stack(
          children: [
            // Ornamen kontur lingkaran halus dengan parallax lembut
            Positioned(
              right: -45,
              top: -35,
              child: IgnorePointer(
                child: ParallaxLayer(
                  speed: 0.16,
                  maxShift: 36,
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.white.withValues(alpha: 0.045),
                        width: 26,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ContentContainer(
              padding: EdgeInsets.symmetric(
                horizontal: width >= 1024 ? 36 : (width >= 640 ? 24 : 16),
                vertical: isMobile ? 28 : 40,
              ),
              child: ScrollReveal(
                distance: 14,
                duration: const Duration(milliseconds: 460),
                child: isMobile || trailingInfo == null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeaderCopy(isMobile),
                          if (trailingInfo != null) ...[
                            const SizedBox(height: 18),
                            trailingInfo!,
                          ],
                          if (actions.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            Wrap(spacing: 10, runSpacing: 10, children: actions),
                          ],
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            flex: 7,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildHeaderCopy(isMobile),
                                if (actions.isNotEmpty) ...[
                                  const SizedBox(height: 20),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: actions,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 28),
                          Flexible(flex: 4, child: trailingInfo!),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCopy(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20,
              height: 2,
              color: AppTheme.warmSand,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                category,
                style: AppTheme.eyebrow(color: AppTheme.warmSand),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: AppTheme.pageTitle(
            isMobile: isMobile,
            color: AppTheme.white,
          ),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.maxReadingWidth),
          child: Text(
            subtitle,
            style: AppTheme.lead(
              isMobile: isMobile,
              color: AppTheme.sageGreen.withValues(alpha: 0.9),
            ),
          ),
        ),
      ],
    );
  }
}

/// Judul seksi editorial dengan eyebrow Title Case yang proporsional & panjang baris terkendali.
class SectionHeading extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionHeading({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 680;

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 2,
              decoration: BoxDecoration(
                color: AppTheme.warmSandDark,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                eyebrow,
                style: AppTheme.eyebrow(color: AppTheme.warmSandDark),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: AppTheme.sectionTitle(
            isMobile: isMobile,
            color: AppTheme.forestGreen,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppTheme.maxReadingWidth),
            child: Text(
              subtitle!,
              style: AppTheme.body(
                size: 14.5,
                color: AppTheme.inkSecondary,
                height: 1.62,
              ),
            ),
          ),
        ],
      ],
    );

    if (trailing == null) return titleBlock;

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 14),
          trailing!,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        trailing!,
      ],
    );
  }
}

/// Badge status bersih dengan latar pastel natural & teks kontras tinggi.
class StatusPill extends StatelessWidget {
  final String label;

  const StatusPill({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final normalized = label.trim().toLowerCase();
    Color fg = AppTheme.statusWarning;
    Color bg = AppTheme.statusWarningBg;
    IconData icon = Icons.schedule_rounded;

    if (normalized == 'siap' ||
        normalized == 'selesai' ||
        normalized == 'terbit' ||
        normalized == 'masuk' ||
        normalized == 'aktif') {
      fg = AppTheme.statusSuccess;
      bg = AppTheme.statusSuccessBg;
      icon = Icons.check_circle_outline_rounded;
    } else if (normalized == 'ditindaklanjuti' ||
        normalized == 'diproses' ||
        normalized == 'proses') {
      fg = AppTheme.statusInfo;
      bg = AppTheme.statusInfoBg;
      icon = Icons.sync_rounded;
    } else if (normalized == 'ditolak') {
      fg = AppTheme.statusDanger;
      bg = AppTheme.statusDangerBg;
      icon = Icons.cancel_outlined;
    } else if (normalized == 'draft') {
      fg = AppTheme.inkSecondary;
      bg = AppTheme.sageGreen;
      icon = Icons.edit_note_rounded;
    } else if (normalized == 'pulang') {
      fg = AppTheme.warmSandDark;
      bg = AppTheme.warmSandLight;
      icon = Icons.logout_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTheme.label(
              size: 11.5,
              color: fg,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Panel Error / Koneksi API gagal dengan tombol muat ulang.
class ApiErrorPanel extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ApiErrorPanel({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.statusWarning.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: AppTheme.statusWarningBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              color: AppTheme.statusWarning,
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Data belum dapat dimuat',
            style: AppTheme.cardTitle(size: 16, color: AppTheme.inkPrimary),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              message,
              style: AppTheme.body(size: 13.5, color: AppTheme.inkSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: AppTheme.primaryButtonStyle(),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: const Text('Muat Ulang Data'),
          ),
        ],
      ),
    );
  }
}

/// Panel kosong standar yang ramah pengguna.
class EmptyStatePanel extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyStatePanel({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppTheme.sageGreen,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppTheme.forestGreen, size: 26),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: AppTheme.cardTitle(size: 16, color: AppTheme.inkPrimary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              subtitle,
              style: AppTheme.body(size: 13.5, color: AppTheme.inkMuted),
              textAlign: TextAlign.center,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Indikator loading selaras identitas Forest Green.
class LoadingStatePanel extends StatelessWidget {
  final String label;

  const LoadingStatePanel({
    super.key,
    this.label = 'Memuat data resmi desa...',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppTheme.forestGreen,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: AppTheme.caption(size: 13, color: AppTheme.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}
