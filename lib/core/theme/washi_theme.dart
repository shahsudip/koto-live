import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';

/// Builds the Washi Editorial Studio light and dark [ThemeData].
abstract final class WashiTheme {
  static ThemeData light() => _build(WashiColors.light, Brightness.light);

  static ThemeData dark() => _build(WashiColors.dark, Brightness.dark);

  static ThemeData _build(WashiColors colors, Brightness brightness) {
    final baseText = GoogleFonts.interTextTheme(
      brightness == Brightness.dark
          ? ThemeData.dark().textTheme
          : ThemeData.light().textTheme,
    ).apply(
      bodyColor: colors.inkPrimary,
      displayColor: colors.inkPrimary,
    );

    final editorialDisplay = GoogleFonts.newsreader(
      color: colors.inkPrimary,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.3,
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.vermilion,
      onPrimary: Colors.white,
      secondary: colors.speakerInks.first,
      onSecondary: Colors.white,
      error: const Color(0xFFB83B3B),
      onError: Colors.white,
      surface: colors.paperElevated,
      onSurface: colors.inkPrimary,
      outline: colors.hairline,
      outlineVariant: colors.hairline,
      surfaceContainerHighest: colors.paper,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.paper,
      extensions: [colors],
      textTheme: baseText.copyWith(
        headlineMedium: editorialDisplay.copyWith(fontSize: 26),
        headlineSmall: editorialDisplay.copyWith(fontSize: 21),
        titleLarge: editorialDisplay.copyWith(fontSize: 19),
        bodyLarge: baseText.bodyLarge?.copyWith(
          fontSize: 16,
          height: 1.55,
          color: colors.inkPrimary,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 14,
          height: 1.5,
          color: colors.inkSecondary,
        ),
        labelSmall: baseText.labelSmall?.copyWith(
          fontSize: 11,
          letterSpacing: 0.4,
          color: colors.inkMuted,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.hairline,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.paper,
        foregroundColor: colors.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: editorialDisplay.copyWith(fontSize: 20),
      ),
      cardTheme: CardThemeData(
        color: colors.paperElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.hairline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.paperElevated,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.vermilion, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.vermilion,
          foregroundColor: Colors.white,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.inkPrimary,
          minimumSize: const Size(44, 44),
          side: BorderSide(color: colors.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}
