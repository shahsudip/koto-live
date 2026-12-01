import 'package:flutter/material.dart';

/// Semantic color and layout tokens for the Washi Editorial Studio aesthetic.
///
/// Inspired by warm Japanese stationery (washi paper, sumi ink, vermilion hanko seal).
@immutable
class WashiColors extends ThemeExtension<WashiColors> {
  const WashiColors({
    required this.paper,
    required this.paperElevated,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.hairline,
    required this.vermilion,
    required this.vermilionSoft,
    required this.speakerInks,
    required this.meInk,
  });

  /// Light mode: warm rice-paper canvas with sumi ink typography.
  static const light = WashiColors(
    paper: Color(0xFFF7F5F0),
    paperElevated: Color(0xFFFFFFFF),
    inkPrimary: Color(0xFF1C1B18),
    inkSecondary: Color(0xFF5C584F),
    inkMuted: Color(0xFF8C877C),
    hairline: Color(0xFFE5E0D5),
    vermilion: Color(0xFFC84B31),
    vermilionSoft: Color(0xFFF7E5E0),
    speakerInks: [
      Color(0xFF2B5B84), // Indigo (Ai)
      Color(0xFF3A6B54), // Pine (Matsu)
      Color(0xFF8A5A2B), // Ochre (Oudo)
      Color(0xFF6E4B7A), // Wisteria (Fuji)
      Color(0xFF3D6E70), // Celadon (Seiji)
      Color(0xFF8C4646), // Plum (Ume)
    ],
    meInk: Color(0xFFC84B31),
  );

  /// Dark mode: warm sumi-ink charcoal with alabaster paper text.
  static const dark = WashiColors(
    paper: Color(0xFF141311),
    paperElevated: Color(0xFF1D1B18),
    inkPrimary: Color(0xFFF2EFE9),
    inkSecondary: Color(0xFFB3ADA2),
    inkMuted: Color(0xFF7D776E),
    hairline: Color(0xFF2B2823),
    vermilion: Color(0xFFE0664D),
    vermilionSoft: Color(0xFF33201C),
    speakerInks: [
      Color(0xFF7BB0D9), // Soft Indigo
      Color(0xFF7CC29F), // Soft Pine
      Color(0xFFD9A56C), // Soft Ochre
      Color(0xFFC29CD4), // Soft Wisteria
      Color(0xFF7EC4C7), // Soft Celadon
      Color(0xFFD98B8B), // Soft Plum
    ],
    meInk: Color(0xFFE0664D),
  );

  final Color paper;
  final Color paperElevated;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color hairline;
  final Color vermilion;
  final Color vermilionSoft;
  final List<Color> speakerInks;
  final Color meInk;

  /// Deterministic ink color for any dynamic speaker label (`Speaker 1`, `Speaker 2`, `Me`).
  Color inkForSpeaker(String speaker) {
    if (speaker == 'Me') return meInk;
    final digits = RegExp(r'\d+').firstMatch(speaker)?.group(0);
    if (digits != null) {
      final parsed = int.tryParse(digits);
      if (parsed != null && parsed > 0) {
        return speakerInks[(parsed - 1) % speakerInks.length];
      }
    }
    return speakerInks[speaker.hashCode.abs() % speakerInks.length];
  }

  @override
  WashiColors copyWith({
    Color? paper,
    Color? paperElevated,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? hairline,
    Color? vermilion,
    Color? vermilionSoft,
    List<Color>? speakerInks,
    Color? meInk,
  }) {
    return WashiColors(
      paper: paper ?? this.paper,
      paperElevated: paperElevated ?? this.paperElevated,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      hairline: hairline ?? this.hairline,
      vermilion: vermilion ?? this.vermilion,
      vermilionSoft: vermilionSoft ?? this.vermilionSoft,
      speakerInks: speakerInks ?? this.speakerInks,
      meInk: meInk ?? this.meInk,
    );
  }

  @override
  WashiColors lerp(ThemeExtension<WashiColors>? other, double t) {
    if (other is! WashiColors) return this;
    return WashiColors(
      paper: Color.lerp(paper, other.paper, t) ?? paper,
      paperElevated: Color.lerp(paperElevated, other.paperElevated, t) ?? paperElevated,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t) ?? inkPrimary,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t) ?? inkSecondary,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      hairline: Color.lerp(hairline, other.hairline, t) ?? hairline,
      vermilion: Color.lerp(vermilion, other.vermilion, t) ?? vermilion,
      vermilionSoft: Color.lerp(vermilionSoft, other.vermilionSoft, t) ?? vermilionSoft,
      speakerInks: t < 0.5 ? speakerInks : other.speakerInks,
      meInk: Color.lerp(meInk, other.meInk, t) ?? meInk,
    );
  }
}

/// Convenience accessor for [WashiColors] from a [BuildContext].
extension WashiThemeX on BuildContext {
  WashiColors get washi =>
      Theme.of(this).extension<WashiColors>() ?? WashiColors.light;
}
