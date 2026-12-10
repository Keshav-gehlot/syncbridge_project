import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Brand palette: "patch cable" ───────────────────────────────
  // Warm paper and graphite neutrals, one cable-orange accent kept to
  // primary actions, and a deep teal for "linked". Replaces the old
  // indigo/teal/rose on navy.
  static const _cable = Color(0xFFC4501C);
  static const _cableDark = Color(0xFFF08A4B);
  static const _linkTeal = Color(0xFF2F6F6A);
  static const _linkTealDark = Color(0xFF7CC4BC);

  // ── Surface tokens ─────────────────────────────────────────────
  static const _lightSurface = Color(0xFFF4F2ED);
  static const _lightCard = Color(0xFFFFFFFF);
  static const _darkSurface = Color(0xFF141516);      // graphite, not navy
  static const _darkCard = Color(0xFF1B1C1E);
  static const _darkContainer = Color(0xFF222325);

  // ─────────────────────────────────────────────────────────────
  static ThemeData get light {
    final cs = ColorScheme.fromSeed(
      seedColor: _cable,
      primary: _cable,
      secondary: _linkTeal,
      tertiary: _linkTeal,
      brightness: Brightness.light,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      surface: _lightSurface,
      onSurface: const Color(0xFF1D1E20),
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFF9F7F3),
      surfaceContainer: const Color(0xFFEFECE6),
      surfaceContainerHigh: const Color(0xFFE6E2DA),
      surfaceContainerHighest: const Color(0xFFDCD7CE),
    );

    return _base(cs, isLight: true);
  }

  static ThemeData get dark {
    final cs = ColorScheme.fromSeed(
      seedColor: _cableDark,
      primary: _cableDark,
      secondary: _linkTealDark,
      tertiary: _linkTealDark,
      brightness: Brightness.dark,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      surface: _darkSurface,
      onSurface: const Color(0xFFECEAE5),
      surfaceContainerLowest: const Color(0xFF0F1011),
      surfaceContainerLow: _darkCard,
      surfaceContainer: _darkContainer,
      surfaceContainerHigh: const Color(0xFF2A2B2D),
      surfaceContainerHighest: const Color(0xFF333436),
    );

    return _base(cs, isLight: false);
  }

  static ThemeData _base(ColorScheme cs, {required bool isLight}) {
    // IBM Plex: an engineering face for a cable-between-devices tool.
    // Bold, tightly tracked headings; regular weight stays quiet for text.
    final textTheme = GoogleFonts.ibmPlexSansTextTheme(
      isLight ? ThemeData.light().textTheme : ThemeData.dark().textTheme,
    ).copyWith(
      displayLarge: GoogleFonts.ibmPlexSans(
        fontWeight: FontWeight.w700, letterSpacing: -1.5),
      displayMedium: GoogleFonts.ibmPlexSans(
        fontWeight: FontWeight.w700, letterSpacing: -1.0),
      headlineLarge: GoogleFonts.ibmPlexSans(
        fontWeight: FontWeight.w700, letterSpacing: -0.5),
      headlineMedium: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w700),
      headlineSmall: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600),
      titleLarge: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600),
      titleMedium: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600),
      labelLarge: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600, letterSpacing: 0.2),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      textTheme: textTheme,
      scaffoldBackgroundColor: cs.surface,
      splashFactory: InkSparkle.splashFactory,

      // ── AppBar ────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.ibmPlexSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: cs.onSurface,
        ),
      ),

      // ── Cards ─────────────────────────────────────────────────
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: isLight
                ? cs.outlineVariant.withValues(alpha: 0.6)
                : cs.outlineVariant.withValues(alpha: 0.15),
          ),
        ),
        color: isLight ? _lightCard : _darkCard,
        shadowColor: cs.shadow.withValues(alpha: 0.08),
        clipBehavior: Clip.antiAlias,
      ),

      // ── Buttons ───────────────────────────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          shape: const StadiumBorder(),
          elevation: 0,
          textStyle: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          shape: const StadiumBorder(),
          side: BorderSide(color: cs.outline.withValues(alpha: 0.5)),
          textStyle: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: GoogleFonts.ibmPlexSans(fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),

      // ── Input ─────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // ── BottomSheet ───────────────────────────────────────────
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        elevation: 0,
        modalElevation: 0,
      ),

      // ── Snackbar ─────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? const Color(0xFF26272A) : cs.surfaceContainerHighest,
        contentTextStyle: GoogleFonts.ibmPlexSans(
          color: isLight ? Colors.white : cs.onSurface,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),

      // ── Chip ─────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide.none,
      ),

      // ── Divider ───────────────────────────────────────────────
      dividerTheme: DividerThemeData(
        color: cs.outlineVariant.withValues(alpha: 0.4),
        thickness: 1,
        space: 1,
      ),

      // ── ListTile ─────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),

      // ── Switch ───────────────────────────────────────────────
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : cs.outline),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? cs.primary
                : cs.surfaceContainerHighest),
      ),
    );
  }
}

/// Shared fills for cards and icon tiles
class AppGradients {
  static LinearGradient glassLight(Color base) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          base.withValues(alpha: 0.9),
          base.withValues(alpha: 0.6),
        ],
      );

  static LinearGradient glassDark(Color base) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          base.withValues(alpha: 0.8),
          base.withValues(alpha: 0.4),
        ],
      );

  // One hue each, light to slightly deeper: reads as a solid fill with a little depth.
  static LinearGradient brand = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFCF5A24), Color(0xFFB54614)],
  );

  static LinearGradient teal = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF357A74), Color(0xFF2A625D)],
  );
}
