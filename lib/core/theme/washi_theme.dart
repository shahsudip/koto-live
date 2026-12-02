import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';

/// Builds the Washi Editorial Studio light and dark [ThemeData].
abstract final class WashiTheme {
  static ThemeData light() => _build(WashiColors.light, Brightness.light);

  static ThemeData dark() => _build(WashiColors.dark, Brightness.dark);

  static ThemeData _build(WashiColors colors, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final baseText =
        GoogleFonts.interTextTheme(
          isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
        ).apply(
          bodyColor: colors.inkPrimary,
          displayColor: colors.inkPrimary,
        );

    final editorialDisplay = GoogleFonts.newsreader(
      color: colors.inkPrimary,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.35,
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.vermilion,
      onPrimary: Colors.white,
      primaryContainer: colors.vermilionSoft,
      onPrimaryContainer: colors.inkPrimary,
      secondary: colors.speakerInks.first,
      onSecondary: Colors.white,
      secondaryContainer: colors.paperSubtle,
      onSecondaryContainer: colors.inkPrimary,
      error: colors.vermilion,
      onError: Colors.white,
      surface: colors.paperElevated,
      onSurface: colors.inkPrimary,
      onSurfaceVariant: colors.inkSecondary,
      surfaceContainerLowest: colors.paperElevated,
      surfaceContainerLow: colors.paper,
      surfaceContainer: colors.paperSubtle,
      surfaceContainerHigh: colors.paperSubtle,
      surfaceContainerHighest: colors.paper,
      outline: colors.hairlineStrong,
      outlineVariant: colors.hairline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.paper,
      extensions: [
        colors,
        WashiMotion.standard,
        WashiHaptics.standard,
      ],
      textTheme: baseText.copyWith(
        headlineMedium: editorialDisplay.copyWith(fontSize: 26, height: 1.25),
        headlineSmall: editorialDisplay.copyWith(fontSize: 21, height: 1.3),
        titleLarge: editorialDisplay.copyWith(fontSize: 19, height: 1.3),
        titleMedium: baseText.titleMedium?.copyWith(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          color: colors.inkPrimary,
        ),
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
        labelLarge: baseText.labelLarge?.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
        labelMedium: baseText.labelMedium?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: colors.inkSecondary,
        ),
        labelSmall: baseText.labelSmall?.copyWith(
          fontSize: 11,
          letterSpacing: 0.35,
          color: colors.inkMuted,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.hairline,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.paperElevated,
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
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.hairline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.paper,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: colors.hairlineStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.hairline),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inkPrimary,
        contentTextStyle: baseText.bodyMedium?.copyWith(
          color: colors.paperElevated,
        ),
        actionTextColor: colors.vermilion,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.paperElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.hairline),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: colors.paperElevated,
          foregroundColor: colors.inkSecondary,
          selectedBackgroundColor: colors.vermilionSoft,
          selectedForegroundColor: colors.vermilion,
          side: BorderSide(color: colors.hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.vermilion;
          return colors.paperSubtle;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.vermilion;
          return colors.hairlineStrong;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.paperSubtle,
        selectedColor: colors.vermilionSoft,
        side: BorderSide(color: colors.hairline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: baseText.labelMedium?.copyWith(color: colors.inkPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.paperElevated,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.vermilion, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.vermilion,
          foregroundColor: Colors.white,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 18,
            vertical: 10,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.inkPrimary,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          side: BorderSide(color: colors.hairlineStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.vermilion,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colors.inkPrimary,
          minimumSize: const Size(44, 44),
        ),
      ),
    );
  }
}
