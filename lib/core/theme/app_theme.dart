import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static const double radius = 14;

  static Color accentSeed(String accentId) {
    switch (accentId) {
      case 'purple':
        return const Color(0xFF9333EA);
      case 'green':
        return const Color(0xFF16A34A);
      case 'orange':
        return const Color(0xFFEA580C);
      case 'pink':
        return const Color(0xFFDB2777);
      case 'custom':
        return const Color(0xFF0D9488);
      case 'blue':
      default:
        return AppColors.primary;
    }
  }

  static ThemeData get light => lightFor('blue');
  static ThemeData get dark => darkFor('blue');

  static ThemeData lightFor(String accentId) {
    final seed = accentSeed(accentId);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    ).copyWith(
      primary: seed,
      onPrimary: Colors.white,
      secondary: accentId == 'blue' ? AppColors.secondary : seed,
      tertiary: AppColors.accent,
      surface: AppColors.surface,
      onSurface: AppColors.text,
    );
    return _build(
      scheme,
      AppColors.background,
      appBarBackground: seed,
      appBarForeground: Colors.white,
    );
  }

  static ThemeData darkFor(String accentId) {
    final seed = accentSeed(accentId);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: accentId == 'blue' ? AppColors.secondary : seed,
      onPrimary: AppColors.darkBackground,
      secondary: AppColors.accent,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkText,
    );
    return _build(
      scheme,
      AppColors.darkBackground,
      appBarBackground: scheme.surface,
      appBarForeground: scheme.onSurface,
    );
  }

  static TextTheme _textTheme(TextTheme base) {
    TextStyle? heading(TextStyle? s) =>
        s == null ? null : GoogleFonts.jost(textStyle: s);
    TextStyle? body(TextStyle? s) =>
        s == null ? null : GoogleFonts.radioCanadaBig(textStyle: s);

    return base.copyWith(
      displayLarge: heading(base.displayLarge),
      displayMedium: heading(base.displayMedium),
      displaySmall: heading(base.displaySmall),
      headlineLarge: heading(base.headlineLarge),
      headlineMedium: heading(base.headlineMedium),
      headlineSmall: heading(base.headlineSmall),
      titleLarge: heading(base.titleLarge),
      titleMedium: heading(base.titleMedium),
      titleSmall: heading(base.titleSmall),
      bodyLarge: body(base.bodyLarge),
      bodyMedium: body(base.bodyMedium),
      bodySmall: body(base.bodySmall),
      labelLarge: body(base.labelLarge),
      labelMedium: body(base.labelMedium),
      labelSmall: body(base.labelSmall),
    );
  }

  static ThemeData _build(
    ColorScheme scheme,
    Color background, {
    required Color appBarBackground,
    required Color appBarForeground,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );

    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBackground,
        foregroundColor: appBarForeground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.jost(
          color: appBarForeground,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 2,
        shadowColor: scheme.primary.withValues(alpha: 0.30),
        shape: shape,
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(48, 48),
          shape: shape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondary.withValues(alpha: 0.28),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.secondary.withValues(alpha: 0.28),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: scheme.surface),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
    );

    return theme.copyWith(textTheme: _textTheme(theme.textTheme));
  }
}
