import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'volterra_ui.dart';

/// Material 3 design tokens for the Volterra VIM Solver.
abstract final class AppTheme {
  static const _teal = VolterraUi.teal;
  static const _purple = VolterraUi.purple;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  /// Instant palette lookup — does not wait for [MaterialApp] to rebuild.
  static ColorScheme colorSchemeFor(bool isDark) =>
      isDark ? _darkScheme : _lightScheme;

  static ThemeData themeFor(bool isDark) => isDark ? dark() : light();

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark ? _darkScheme : _lightScheme;

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    final refinedText = textTheme.copyWith(
      headlineSmall: GoogleFonts.playfairDisplay(
        textStyle: textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: scheme.onSurface,
        ),
      ),
      titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: textTheme.bodyMedium?.copyWith(height: 1.5),
      bodySmall: textTheme.bodySmall?.copyWith(height: 1.45),
    );

    return base.copyWith(
      textTheme: refinedText,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: GoogleFonts.playfairDisplay(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.65)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
          fontSize: 13,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    );
  }

  static final ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: VolterraUi.tealDim,
    onPrimary: Colors.white,
    primaryContainer: VolterraUi.teal.withValues(alpha: 0.18),
    onPrimaryContainer: VolterraUi.tealDim,
    secondary: _purple,
    onSecondary: Colors.white,
    secondaryContainer: _purple.withValues(alpha: 0.12),
    onSecondaryContainer: _purple,
    tertiary: VolterraUi.coral,
    onTertiary: Colors.white,
    error: const Color(0xFFDC2626),
    onError: Colors.white,
    surface: const Color(0xFFF8FAFC),
    onSurface: const Color(0xFF0F172A),
    onSurfaceVariant: const Color(0xFF64748B),
    outline: VolterraUi.lightStroke,
    outlineVariant: VolterraUi.lightStroke,
    shadow: Colors.black26,
    surfaceContainerHighest: const Color(0xFFF1F5F9),
    surfaceContainerHigh: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainerLowest: const Color(0xFFF8FAFC),
  );

  static final ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: VolterraUi.tealDark,
    onPrimary: VolterraUi.bgDeep,
    primaryContainer: _teal.withValues(alpha: 0.18),
    onPrimaryContainer: VolterraUi.tealDark,
    secondary: _purple,
    onSecondary: Colors.white,
    secondaryContainer: _purple.withValues(alpha: 0.15),
    onSecondaryContainer: _purple,
    tertiary: VolterraUi.coral,
    onTertiary: Colors.white,
    error: const Color(0xFFEF4444),
    onError: Colors.white,
    surface: VolterraUi.bgDeep,
    onSurface: const Color(0xFFF1F5F9),
    onSurfaceVariant: const Color(0xFF94A3B8),
    outline: VolterraUi.border,
    outlineVariant: VolterraUi.border.withValues(alpha: 0.7),
    shadow: Colors.black,
    surfaceContainerHighest: VolterraUi.cardInner,
    surfaceContainerHigh: VolterraUi.card,
    surfaceContainer: VolterraUi.card,
    surfaceContainerLow: VolterraUi.card,
    surfaceContainerLowest: VolterraUi.bgElevated,
  );
}
