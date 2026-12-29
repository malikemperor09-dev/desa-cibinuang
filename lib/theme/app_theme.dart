import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design System Desa Cibinuang — Konsep: Modern Natural Government Website
///
/// Hanya menggunakan 2 keluarga font utama:
/// 1. Plus Jakarta Sans — untuk Heading (Display, H1, H2, H3, H4) & Label struktural
/// 2. Inter — untuk Body Copy, Lead Paragraph, Caption, dan Metadata
///
/// Skala Tipografi Disiplin:
/// - Display (Hero): 42px desktop / 28px mobile | w700 | height 1.16 | tracking -0.6
/// - H1 (Page Title): 32px desktop / 24px mobile | w700 | height 1.22 | tracking -0.4
/// - H2 (Section Title): 26px desktop / 21px mobile | w600 | height 1.26 | tracking -0.3
/// - H3 (Card / Entry Title): 18px | w600 | height 1.34 | tracking -0.15
/// - H4 (Sub-entry Title): 15.5px | w600 | height 1.38 | tracking -0.1
/// - Lead (Intro Paragraph): 16px desktop / 14.5px mobile | w400 | height 1.68
/// - Body (Prose / Content): 14.5px | w400 | height 1.68
/// - Eyebrow (Section Kicker): 12.5px | w600 | height 1.3 | tracking 0.25 (Sentence/Title Case, bukan ALL-CAPS berlebihan)
/// - Caption / Meta: 12.5px | w400–w500 | height 1.45
class AppTheme {
  // Primary Palette
  static const Color forestGreen = Color(0xFF173F35);
  static const Color deepForest = Color(0xFF0E2922);
  static const Color pineMuted = Color(0xFF26574A);
  static const Color sageGreen = Color(0xFFE9F0E9);
  static const Color sageBorder = Color(0xFFD1DFD1);
  static const Color warmSand = Color(0xFFD4AD70);
  static const Color warmSandDark = Color(0xFF8C662B);
  static const Color warmSandLight = Color(0xFFF6EFE2);
  static const Color cream = Color(0xFFF8F7F2);
  static const Color white = Color(0xFFFFFFFF);

  // Neutral & Text Hierarchy
  static const Color inkPrimary = Color(0xFF16241F);
  static const Color inkSecondary = Color(0xFF42544E);
  static const Color inkMuted = Color(0xFF697B74);
  static const Color borderSubtle = Color(0xFFE1E5DD);

  // Semantic Status Colors
  static const Color statusSuccess = Color(0xFF1F6E4B);
  static const Color statusSuccessBg = Color(0xFFE6F4ED);
  static const Color statusWarning = Color(0xFFB36B16);
  static const Color statusWarningBg = Color(0xFFFCF2E3);
  static const Color statusInfo = Color(0xFF1D5C7A);
  static const Color statusInfoBg = Color(0xFFE6F1F7);
  static const Color statusDanger = Color(0xFFB43838);
  static const Color statusDangerBg = Color(0xFFFBEAEA);

  // Radius & Layout Constants (sudut tegas & proporsional, tidak membulat berlebihan)
  static const double radiusSm = 6.0;
  static const double radiusMd = 10.0;
  static const double radiusLg = 12.0;
  static const double maxContentWidth = 1180.0;
  static const double maxReadingWidth = 660.0;

  static const String kuninganLogoAsset =
      'assets/images/logo_kabupaten_kuningan.png';
  static const String navbarLogoAsset = 'assets/images/logo_navbar.png';
  static const String footerLogoAsset = 'assets/images/logo_footer.png';

  static const String kuninganLogoUrl =
      'assets/images/logo_kabupaten_kuningan.png';

  // Foto kehidupan & lanskap desa agraris Jawa Barat / Nusantara
  static const String heroVillagePhotoUrl =
      'https://images.unsplash.com/photo-1518548419970-58e3b4079ab2?auto=format&fit=crop&w=1800&q=80';
  static const String paddyFieldPhotoUrl =
      'https://images.unsplash.com/photo-1537996194471-e657df975ab4?auto=format&fit=crop&w=1200&q=80';
  static const String communityPhotoUrl =
      'https://images.unsplash.com/photo-1596422846543-75c6fc197f07?auto=format&fit=crop&w=1200&q=80';

  // ==================== SEMANTIC TYPOGRAPHY SCALE ====================

  static TextStyle displayTitle({
    bool isMobile = false,
    Color color = white,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: isMobile ? 28 : 42,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.16,
      letterSpacing: isMobile ? -0.4 : -0.7,
    );
  }

  static TextStyle pageTitle({
    bool isMobile = false,
    Color color = white,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: isMobile ? 24 : 32,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.22,
      letterSpacing: -0.4,
    );
  }

  static TextStyle sectionTitle({
    bool isMobile = false,
    Color color = forestGreen,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: isMobile ? 21 : 26,
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.26,
      letterSpacing: -0.3,
    );
  }

  static TextStyle cardTitle({
    double size = 17.5,
    Color color = inkPrimary,
    FontWeight weight = FontWeight.w600,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.34,
      letterSpacing: -0.15,
    );
  }

  static TextStyle eyebrow({
    Color color = warmSandDark,
    double size = 12.5,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.3,
      letterSpacing: 0.25,
    );
  }

  static TextStyle lead({
    bool isMobile = false,
    Color color = inkSecondary,
  }) {
    return GoogleFonts.inter(
      fontSize: isMobile ? 14.5 : 16,
      fontWeight: FontWeight.w400,
      color: color,
      height: 1.68,
    );
  }

  /// General heading helper (dipertahankan untuk fleksibilitas komponen yang ada,
  /// namun dibatasi ketebalan default ke w600 agar tidak semua teks terlalu tebal).
  static TextStyle heading({
    double size = 22,
    FontWeight weight = FontWeight.w600,
    Color color = inkPrimary,
    double height = 1.28,
    double? letterSpacing,
  }) {
    final resolvedTracking =
        letterSpacing ?? (size >= 28 ? -0.45 : (size >= 18 ? -0.2 : -0.1));
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: resolvedTracking,
    );
  }

  static TextStyle body({
    double size = 14.5,
    FontWeight weight = FontWeight.w400,
    Color color = inkSecondary,
    double height = 1.65,
    double? letterSpacing,
  }) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle caption({
    double size = 12.5,
    FontWeight weight = FontWeight.w400,
    Color color = inkMuted,
    double height = 1.45,
  }) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  static TextStyle label({
    double size = 12.5,
    FontWeight weight = FontWeight.w600,
    Color color = forestGreen,
    double letterSpacing = 0.15,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  static List<BoxShadow> softShadow({double opacity = 0.05}) {
    return [
      BoxShadow(
        color: forestGreen.withValues(alpha: opacity),
        blurRadius: 18,
        offset: const Offset(0, 6),
      ),
    ];
  }

  static InputDecoration inputDecoration({
    required String label,
    String? hint,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: body(size: 13.5, color: inkSecondary, weight: FontWeight.w500),
      hintStyle: body(size: 13, color: inkMuted),
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, size: 19, color: forestGreen)
          : null,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusMd),
        borderSide: const BorderSide(color: borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusMd),
        borderSide: const BorderSide(color: borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusMd),
        borderSide: const BorderSide(color: forestGreen, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusMd),
        borderSide: const BorderSide(color: statusDanger),
      ),
    );
  }

  static ButtonStyle primaryButtonStyle({
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    Color backgroundColor = forestGreen,
    Color foregroundColor = white,
  }) {
    return ElevatedButton.styleFrom(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      elevation: 0,
      padding: padding,
      textStyle: GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusMd),
      ),
    );
  }

  static ButtonStyle warmSandButtonStyle({
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
  }) {
    return ElevatedButton.styleFrom(
      backgroundColor: warmSand,
      foregroundColor: deepForest,
      elevation: 0,
      padding: padding,
      textStyle: GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusMd),
      ),
    );
  }

  static ButtonStyle secondaryOutlineStyle({
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
    Color borderColor = forestGreen,
    Color foregroundColor = forestGreen,
  }) {
    return OutlinedButton.styleFrom(
      foregroundColor: foregroundColor,
      side: BorderSide(color: borderColor, width: 1.2),
      padding: padding,
      textStyle: GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusMd),
      ),
    );
  }

  static ThemeData buildTheme() {
    final baseText = GoogleFonts.interTextTheme();
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: const ColorScheme.light(
        primary: forestGreen,
        onPrimary: white,
        secondary: warmSand,
        onSecondary: deepForest,
        surface: white,
        onSurface: inkPrimary,
        error: statusDanger,
      ),
      textTheme: baseText.copyWith(
        displayLarge: displayTitle(color: inkPrimary),
        displayMedium: pageTitle(color: inkPrimary),
        headlineMedium: sectionTitle(color: inkPrimary),
        titleLarge: cardTitle(size: 19),
        titleMedium: cardTitle(size: 16),
        bodyLarge: body(size: 15.5, color: inkPrimary),
        bodyMedium: body(size: 14.5, color: inkSecondary),
        bodySmall: caption(size: 12.5, color: inkMuted),
      ),
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 24,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
        contentTextStyle: body(size: 13.5, color: white, weight: FontWeight.w500),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: primaryButtonStyle(),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: secondaryOutlineStyle(),
      ),
    );
  }
}
