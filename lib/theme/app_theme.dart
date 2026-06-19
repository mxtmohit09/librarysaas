import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ─────────────────────────────────────────────
///  AppTheme — Premium Design Token System v2
///  Deep Indigo / Violet — Library Management
/// ─────────────────────────────────────────────
class AppTheme {
  AppTheme._();

  // ── 🎨 BRAND COLORS ──────────────────────────────────────────
  static const Color brandColor     = Color(0xFF6366F1); // Indigo-500
  static const Color brandLight     = Color(0xFFEEF2FF); // Indigo-50
  static const Color brandMid       = Color(0xFFC7D2FE); // Indigo-200
  static const Color brandDark      = Color(0xFF4338CA); // Indigo-700
  static const Color brandDeep      = Color(0xFF312E81); // Indigo-900

  // ── Accent ──
  static const Color accent         = Color(0xFF8B5CF6); // Violet-500
  static const Color accentLight    = Color(0xFFF5F3FF); // Violet-50

  // ── Background system ──────────────────────────────────────────
  static const Color background     = Color(0xFFF8F9FF); // Very slight blue-tint white
  static const Color surface        = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF1F5F9); // Slate-100
  static const Color surfaceElevated= Color(0xFFFAFBFF); // Barely elevated
  static const Color border         = Color(0xFFE2E8F0); // Slate-200
  static const Color borderLight    = Color(0xFFF1F5F9); // Slate-100

  // ── Text palette ──────────────────────────────────────────────
  static const Color textPrimary    = Color(0xFF0F172A); // Slate-900
  static const Color textSecondary  = Color(0xFF475569); // Slate-600
  static const Color textTertiary   = Color(0xFF94A3B8); // Slate-400
  static const Color textOnBrand    = Color(0xFFFFFFFF);

  // ── Semantic colours ──────────────────────────────────────────
  static const Color success        = Color(0xFF10B981); // Emerald-500
  static const Color successLight   = Color(0xFFD1FAE5); // Emerald-100
  static const Color successDark    = Color(0xFF059669); // Emerald-600

  static const Color warning        = Color(0xFFF59E0B); // Amber-500
  static const Color warningLight   = Color(0xFFFEF3C7); // Amber-100
  static const Color warningDark    = Color(0xFFD97706); // Amber-600

  static const Color error          = Color(0xFFEF4444); // Red-500
  static const Color errorLight     = Color(0xFFFEE2E2); // Red-100
  static const Color errorDark      = Color(0xFFDC2626); // Red-600

  static const Color info           = Color(0xFF3B82F6); // Blue-500
  static const Color infoLight      = Color(0xFFDBEAFE); // Blue-100

  // ── Seat state colours (Status View) ──────────────────────────
  static const Color seatEmpty      = Color(0xFFFFFFFF);
  static const Color seatEmptyBorder= Color(0xFFCBD5E1);
  static const Color seatOccupied   = Color(0xFF10B981);
  static const Color seatBlocked    = Color(0xFFEF4444);
  static const Color seatAssigned   = Color(0xFFF59E0B);

  // ── Seat state colours (Fee View) ─────────────────────────────
  static const Color feePaid        = Color(0xFF3B82F6);
  static const Color feeDue         = Color(0xFFEF4444);
  static const Color feeInactive    = Color(0xFFE2E8F0);

  // ── Shadows ───────────────────────────────────────────────────
  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: const Color(0xFF6366F1).withValues(alpha: 0.06),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.03),
      blurRadius: 6,
      offset: const Offset(0, 1),
    ),
  ];

  static List<BoxShadow> get floatingShadow => [
    BoxShadow(
      color: const Color(0xFF6366F1).withValues(alpha: 0.28),
      blurRadius: 28,
      offset: const Offset(0, 10),
    ),
    BoxShadow(
      color: const Color(0xFF6366F1).withValues(alpha: 0.12),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get navShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.08),
      blurRadius: 24,
      offset: const Offset(0, -4),
    ),
    BoxShadow(
      color: const Color(0xFF6366F1).withValues(alpha: 0.04),
      blurRadius: 8,
      offset: const Offset(0, -2),
    ),
  ];

  // ── Brand Gradient (Legacy placeholder, now solid colors) ──────
  static const LinearGradient brandGradient = LinearGradient(
    colors: [brandColor, brandColor],
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: [brandColor, brandColor],
  );

  static const LinearGradient successGradient = LinearGradient(
    colors: [success, success],
  );

  static const LinearGradient warningGradient = LinearGradient(
    colors: [warning, warning],
  );

  static const LinearGradient errorGradient = LinearGradient(
    colors: [error, error],
  );

  // ── Border Radius ─────────────────────────────────────────────
  static const double radiusXs   = 6;
  static const double radiusSm   = 10;
  static const double radiusMd   = 14;
  static const double radiusLg   = 18;
  static const double radiusXl   = 24;
  static const double radiusXxl  = 32;
  static const double radiusFull = 100;

  // ── Spacing ───────────────────────────────────────────────────
  static const double spacingXs  = 4;
  static const double spacingSm  = 8;
  static const double spacingMd  = 16;
  static const double spacingLg  = 24;
  static const double spacingXl  = 32;

  // ─────────────────────────────────────────────────────────────
  //  Light Theme
  // ─────────────────────────────────────────────────────────────
  static ThemeData get lightTheme {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: brandColor,
        brightness: Brightness.light,
        primary: brandColor,
        primaryContainer: brandLight,
        secondary: accent,
        surface: surface,
        surfaceContainerHighest: surfaceVariant,
        error: error,
      ),
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.inter(
          fontSize: 34, fontWeight: FontWeight.w800,
          color: textPrimary, letterSpacing: -1.0, height: 1.1,
        ),
        headlineLarge: GoogleFonts.inter(
          fontSize: 28, fontWeight: FontWeight.w700,
          color: textPrimary, letterSpacing: -0.5,
        ),
        headlineMedium: GoogleFonts.inter(
          fontSize: 24, fontWeight: FontWeight.w700,
          color: textPrimary, letterSpacing: -0.3,
        ),
        titleLarge: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w600,
          color: textPrimary, letterSpacing: -0.2,
        ),
        titleMedium: GoogleFonts.inter(
          fontSize: 15, fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        bodyLarge: GoogleFonts.inter(
          fontSize: 16, fontWeight: FontWeight.w400,
          color: textPrimary, height: 1.5,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w400,
          color: textSecondary, height: 1.5,
        ),
        labelLarge: GoogleFonts.inter(
          fontSize: 14, fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        labelSmall: GoogleFonts.inter(
          fontSize: 11, fontWeight: FontWeight.w600,
          letterSpacing: 0.6, color: textTertiary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w700, color: textPrimary,
        ),
        iconTheme: const IconThemeData(color: textSecondary, size: 22),
        shape: const Border(bottom: BorderSide(color: border, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: brandColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: error, width: 2),
        ),
        hintStyle: GoogleFonts.inter(fontSize: 14, color: textTertiary),
        labelStyle: GoogleFonts.inter(fontSize: 13, color: textSecondary, fontWeight: FontWeight.w500),
        prefixIconColor: textTertiary,
        suffixIconColor: textTertiary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brandColor,
          foregroundColor: textOnBrand,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: border, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMd),
          ),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brandColor,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceVariant,
        selectedColor: brandColor,
        labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusFull)),
        side: const BorderSide(color: border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textPrimary,
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      dividerTheme: const DividerThemeData(
        color: border, thickness: 1, space: 1,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: brandColor,
        unselectedItemColor: textTertiary,
        elevation: 0,
        selectedLabelStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: brandColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusXl)),
        elevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(radiusXl),
            topRight: Radius.circular(radiusXl),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: brandColor,
        linearTrackColor: brandLight,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return brandColor;
          return Colors.transparent;
        }),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: const BorderSide(color: border, width: 1.5),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return textTertiary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return brandColor;
          return border;
        }),
      ),
    );
  }
}
