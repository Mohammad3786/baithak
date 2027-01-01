import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// Calm editorial color tokens for Baithak (Light Ivory & Dark Charcoal).
@immutable
class BaithakColors extends ThemeExtension<BaithakColors> {
  const BaithakColors({
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.border,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.woodDark,
    required this.woodMid,
    required this.woodLight,
    required this.felt,
    required this.boardIvory,
    required this.boardWarm,
    required this.sage,
    required this.ochre,
    required this.slate,
    required this.danger,
  });

  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color border;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color woodDark;
  final Color woodMid;
  final Color woodLight;
  final Color felt;
  final Color boardIvory;
  final Color boardWarm;
  final Color sage;
  final Color ochre;
  final Color slate;
  final Color danger;

  /// Warm Ivory light palette — editorial, quiet, paper-like.
  static const light = BaithakColors(
    bg: Color(0xFFF6F2EA),
    surface: Color(0xFFEEE8DC),
    surfaceElevated: Color(0xFFFFFDF9),
    surfaceMuted: Color(0xFFE7E0D3),
    border: Color(0xFFDDD5C6),
    ink: Color(0xFF1F1A16),
    inkMuted: Color(0xFF625950),
    inkFaint: Color(0xFF93897E),
    accent: Color(0xFFB55233),
    accentSoft: Color(0xFFF0DFD6),
    onAccent: Color(0xFFFFFDF9),
    woodDark: Color(0xFF5A3D2B),
    woodMid: Color(0xFF8B6244),
    woodLight: Color(0xFFD6BE9C),
    felt: Color(0xFF3E5649),
    boardIvory: Color(0xFFFAF5EC),
    boardWarm: Color(0xFFEDE2CE),
    sage: Color(0xFF477259),
    ochre: Color(0xFFC28A2E),
    slate: Color(0xFF3B6082),
    danger: Color(0xFFA93B2F),
  );

  /// Warm Charcoal dark palette — cozy evening tabletop feel.
  static const dark = BaithakColors(
    bg: Color(0xFF161311),
    surface: Color(0xFF1E1A17),
    surfaceElevated: Color(0xFF27221E),
    surfaceMuted: Color(0xFF2F2924),
    border: Color(0xFF3A332D),
    ink: Color(0xFFF2ECE2),
    inkMuted: Color(0xFFB3A99B),
    inkFaint: Color(0xFF7E756A),
    accent: Color(0xFFD87958),
    accentSoft: Color(0xFF3A251E),
    onAccent: Color(0xFF181411),
    woodDark: Color(0xFF3B271B),
    woodMid: Color(0xFF6D4B33),
    woodLight: Color(0xFFB89B75),
    felt: Color(0xFF2C4035),
    boardIvory: Color(0xFFE8DEC9),
    boardWarm: Color(0xFFD8C9AE),
    sage: Color(0xFF639A79),
    ochre: Color(0xFFDAA84E),
    slate: Color(0xFF608AB0),
    danger: Color(0xFFD66A5E),
  );

  /// Color + shape palette for the 4 board seats (colorblind-safe).
  Color seatColor(int colorIndex) {
    switch (colorIndex % 4) {
      case 0:
        return accent; // Terracotta
      case 1:
        return sage; // Sage
      case 2:
        return ochre; // Ochre
      default:
        return slate; // Slate Blue
    }
  }

  static TokenShape seatShape(int colorIndex) {
    switch (colorIndex % 4) {
      case 0:
        return TokenShape.circle;
      case 1:
        return TokenShape.diamond;
      case 2:
        return TokenShape.triangle;
      default:
        return TokenShape.square;
    }
  }

  @override
  BaithakColors copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? border,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? woodDark,
    Color? woodMid,
    Color? woodLight,
    Color? felt,
    Color? boardIvory,
    Color? boardWarm,
    Color? sage,
    Color? ochre,
    Color? slate,
    Color? danger,
  }) {
    return BaithakColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkFaint: inkFaint ?? this.inkFaint,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      woodDark: woodDark ?? this.woodDark,
      woodMid: woodMid ?? this.woodMid,
      woodLight: woodLight ?? this.woodLight,
      felt: felt ?? this.felt,
      boardIvory: boardIvory ?? this.boardIvory,
      boardWarm: boardWarm ?? this.boardWarm,
      sage: sage ?? this.sage,
      ochre: ochre ?? this.ochre,
      slate: slate ?? this.slate,
      danger: danger ?? this.danger,
    );
  }

  @override
  BaithakColors lerp(ThemeExtension<BaithakColors>? other, double t) {
    if (other is! BaithakColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return BaithakColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceElevated: l(surfaceElevated, other.surfaceElevated),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      border: l(border, other.border),
      ink: l(ink, other.ink),
      inkMuted: l(inkMuted, other.inkMuted),
      inkFaint: l(inkFaint, other.inkFaint),
      accent: l(accent, other.accent),
      accentSoft: l(accentSoft, other.accentSoft),
      onAccent: l(onAccent, other.onAccent),
      woodDark: l(woodDark, other.woodDark),
      woodMid: l(woodMid, other.woodMid),
      woodLight: l(woodLight, other.woodLight),
      felt: l(felt, other.felt),
      boardIvory: l(boardIvory, other.boardIvory),
      boardWarm: l(boardWarm, other.boardWarm),
      sage: l(sage, other.sage),
      ochre: l(ochre, other.ochre),
      slate: l(slate, other.slate),
      danger: l(danger, other.danger),
    );
  }
}

extension BaithakThemeContext on BuildContext {
  BaithakColors get bc =>
      Theme.of(this).extension<BaithakColors>() ?? BaithakColors.light;

  TextTheme get bt => Theme.of(this).textTheme;
}

class BaithakTheme {
  const BaithakTheme._();

  static const String serifFont = 'Newsreader';
  static const String sansFont = 'PlusJakartaSans';
  static const String hindiFont = 'NotoSansDevanagari';

  static TextTheme _buildTextTheme(BaithakColors c, bool isHindi) {
    final displayFamily = isHindi ? hindiFont : serifFont;
    final uiFamily = isHindi ? hindiFont : sansFont;
    final fallback = isHindi
        ? const [sansFont, serifFont]
        : const [hindiFont];

    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: fallback,
        fontSize: isHindi ? 34 : 38,
        fontWeight: FontWeight.w500,
        letterSpacing: isHindi ? 0 : -0.8,
        height: 1.12,
        color: c.ink,
      ),
      displaySmall: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: fallback,
        fontSize: isHindi ? 26 : 30,
        fontWeight: FontWeight.w500,
        letterSpacing: isHindi ? 0 : -0.5,
        height: 1.18,
        color: c.ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: fallback,
        fontSize: isHindi ? 22 : 24,
        fontWeight: FontWeight.w500,
        letterSpacing: isHindi ? 0 : -0.35,
        height: 1.24,
        color: c.ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: fallback,
        fontSize: isHindi ? 19 : 20,
        fontWeight: FontWeight.w500,
        letterSpacing: isHindi ? 0 : -0.2,
        height: 1.28,
        color: c.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: isHindi ? 0 : -0.1,
        height: 1.35,
        color: c.ink,
      ),
      titleSmall: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: c.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: c.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: c.inkMuted,
      ),
      bodySmall: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: c.inkFaint,
      ),
      labelLarge: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: isHindi ? 0 : 0.1,
        color: c.ink,
      ),
      labelMedium: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: isHindi ? 0 : 0.25,
        color: c.inkMuted,
      ),
      labelSmall: TextStyle(
        fontFamily: uiFamily,
        fontFamilyFallback: fallback,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: isHindi ? 0 : 0.35,
        color: c.inkFaint,
      ),
    );
  }

  static ThemeData build({required Brightness brightness, required bool isHindi}) {
    final c = brightness == Brightness.dark ? BaithakColors.dark : BaithakColors.light;
    final textTheme = _buildTextTheme(c, isHindi);
    final baseScheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.sage,
      onSecondary: c.onAccent,
      error: c.danger,
      onError: c.onAccent,
      surface: c.surfaceElevated,
      onSurface: c.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: c.bg,
      textTheme: textTheme,
      extensions: [c],
      dividerColor: c.border,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: c.ink,
        titleTextStyle: textTheme.headlineSmall,
        iconTheme: IconThemeData(color: c.ink, size: 22),
      ),
      cardTheme: CardThemeData(
        color: c.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.border, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          minimumSize: const Size(48, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: c.border, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          minimumSize: const Size(48, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.onAccent;
          return c.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.accent;
          return c.surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return c.border;
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: c.bg),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: c.border),
        ),
      ),
    );
  }
}
