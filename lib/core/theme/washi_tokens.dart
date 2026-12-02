import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tier-1 Washi color primitives named by lightness / hue role (private to theme layer).
abstract final class _WashiPrimitives {
  // Light warm rice paper & sumi ink scale
  static const paper97 = Color(0xFFF6F3EC);
  static const paper99 = Color(0xFFFFFEFB);
  static const paper93 = Color(0xFFEDE8DC);
  static const ink12 = Color(0xFF1A1916);
  static const ink38 = Color(0xFF565148);
  static const ink54 = Color(0xFF706A5E);
  static const hairline86 = Color(0xFFE2DBD0);
  static const hairline76 = Color(0xFFCFC6B7);

  // Dark sumi charcoal & alabaster scale
  static const sumi08 = Color(0xFF12110F);
  static const sumi13 = Color(0xFF1C1A17);
  static const sumi18 = Color(0xFF26231F);
  static const alabaster95 = Color(0xFFF3EFE8);
  static const alabaster72 = Color(0xFFB8B1A5);
  static const alabaster56 = Color(0xFF8F887D);
  static const sumiLine22 = Color(0xFF2E2A24);
  static const sumiLine32 = Color(0xFF423D35);

  // Vermilion hanko seal accent
  static const vermilionLight = Color(0xFFC24129);
  static const vermilionSoftLight = Color(0xFFFBE8E3);
  static const vermilionDark = Color(0xFFE66D55);
  static const vermilionSoftDark = Color(0xFF361F1A);

  // Semantic status accents (always paired with icon + text label)
  static const pineLight = Color(0xFF2A6248);
  static const pineSoftLight = Color(0xFFE6F2EC);
  static const pineDark = Color(0xFF6EC49A);
  static const pineSoftDark = Color(0xFF182C22);

  static const ochreLight = Color(0xFF8F5818);
  static const ochreSoftLight = Color(0xFFFAF0E1);
  static const ochreDark = Color(0xFFE0A660);
  static const ochreSoftDark = Color(0xFF312415);
}

/// Semantic color tokens for the Washi Editorial Studio aesthetic.
///
/// Inspired by warm Japanese stationery (washi paper, sumi ink, vermilion hanko seal).
@immutable
class WashiColors extends ThemeExtension<WashiColors> {
  const WashiColors({
    required this.paper,
    required this.paperElevated,
    required this.paperSubtle,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.hairline,
    required this.hairlineStrong,
    required this.vermilion,
    required this.vermilionSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.speakerInks,
    required this.meInk,
  });

  /// Light mode: warm rice-paper canvas with high-contrast sumi ink typography.
  static const light = WashiColors(
    paper: _WashiPrimitives.paper97,
    paperElevated: _WashiPrimitives.paper99,
    paperSubtle: _WashiPrimitives.paper93,
    inkPrimary: _WashiPrimitives.ink12,
    inkSecondary: _WashiPrimitives.ink38,
    inkMuted: _WashiPrimitives.ink54,
    hairline: _WashiPrimitives.hairline86,
    hairlineStrong: _WashiPrimitives.hairline76,
    vermilion: _WashiPrimitives.vermilionLight,
    vermilionSoft: _WashiPrimitives.vermilionSoftLight,
    success: _WashiPrimitives.pineLight,
    successSoft: _WashiPrimitives.pineSoftLight,
    warning: _WashiPrimitives.ochreLight,
    warningSoft: _WashiPrimitives.ochreSoftLight,
    speakerInks: [
      Color(0xFF23537D), // Indigo (Ai)
      Color(0xFF2A6248), // Pine (Matsu)
      Color(0xFF8C5320), // Ochre (Oudo)
      Color(0xFF6B437A), // Wisteria (Fuji)
      Color(0xFF2D6568), // Celadon (Seiji)
      Color(0xFF8B3E44), // Plum (Ume)
    ],
    meInk: _WashiPrimitives.vermilionLight,
  );

  /// Dark mode: warm sumi-ink charcoal with crisp alabaster paper text.
  static const dark = WashiColors(
    paper: _WashiPrimitives.sumi08,
    paperElevated: _WashiPrimitives.sumi13,
    paperSubtle: _WashiPrimitives.sumi18,
    inkPrimary: _WashiPrimitives.alabaster95,
    inkSecondary: _WashiPrimitives.alabaster72,
    inkMuted: _WashiPrimitives.alabaster56,
    hairline: _WashiPrimitives.sumiLine22,
    hairlineStrong: _WashiPrimitives.sumiLine32,
    vermilion: _WashiPrimitives.vermilionDark,
    vermilionSoft: _WashiPrimitives.vermilionSoftDark,
    success: _WashiPrimitives.pineDark,
    successSoft: _WashiPrimitives.pineSoftDark,
    warning: _WashiPrimitives.ochreDark,
    warningSoft: _WashiPrimitives.ochreSoftDark,
    speakerInks: [
      Color(0xFF7EB6E0), // Soft Indigo
      Color(0xFF79C7A1), // Soft Pine
      Color(0xFFE0AA6F), // Soft Ochre
      Color(0xFFC8A0DC), // Soft Wisteria
      Color(0xFF7CC8CB), // Soft Celadon
      Color(0xFFE08E93), // Soft Plum
    ],
    meInk: _WashiPrimitives.vermilionDark,
  );

  final Color paper;
  final Color paperElevated;
  final Color paperSubtle;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color hairline;
  final Color hairlineStrong;
  final Color vermilion;
  final Color vermilionSoft;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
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
    Color? paperSubtle,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? hairline,
    Color? hairlineStrong,
    Color? vermilion,
    Color? vermilionSoft,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    List<Color>? speakerInks,
    Color? meInk,
  }) {
    return WashiColors(
      paper: paper ?? this.paper,
      paperElevated: paperElevated ?? this.paperElevated,
      paperSubtle: paperSubtle ?? this.paperSubtle,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      hairline: hairline ?? this.hairline,
      hairlineStrong: hairlineStrong ?? this.hairlineStrong,
      vermilion: vermilion ?? this.vermilion,
      vermilionSoft: vermilionSoft ?? this.vermilionSoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      speakerInks: speakerInks ?? this.speakerInks,
      meInk: meInk ?? this.meInk,
    );
  }

  @override
  WashiColors lerp(ThemeExtension<WashiColors>? other, double t) {
    if (other is! WashiColors) return this;
    return WashiColors(
      paper: Color.lerp(paper, other.paper, t) ?? paper,
      paperElevated:
          Color.lerp(paperElevated, other.paperElevated, t) ?? paperElevated,
      paperSubtle: Color.lerp(paperSubtle, other.paperSubtle, t) ?? paperSubtle,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t) ?? inkPrimary,
      inkSecondary:
          Color.lerp(inkSecondary, other.inkSecondary, t) ?? inkSecondary,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      hairline: Color.lerp(hairline, other.hairline, t) ?? hairline,
      hairlineStrong:
          Color.lerp(hairlineStrong, other.hairlineStrong, t) ?? hairlineStrong,
      vermilion: Color.lerp(vermilion, other.vermilion, t) ?? vermilion,
      vermilionSoft:
          Color.lerp(vermilionSoft, other.vermilionSoft, t) ?? vermilionSoft,
      success: Color.lerp(success, other.success, t) ?? success,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      speakerInks: t < 0.5 ? speakerInks : other.speakerInks,
      meInk: Color.lerp(meInk, other.meInk, t) ?? meInk,
    );
  }
}

/// Motion duration and curve tokens that automatically collapse to zero under reduced motion.
@immutable
class WashiMotion extends ThemeExtension<WashiMotion> {
  const WashiMotion({
    required this.fast,
    required this.medium,
    required this.slow,
    required this.standardCurve,
    required this.enterCurve,
  });

  static const standard = WashiMotion(
    fast: Duration(milliseconds: 120),
    medium: Duration(milliseconds: 220),
    slow: Duration(milliseconds: 360),
    standardCurve: Curves.easeOutCubic,
    enterCurve: Curves.easeOutQuart,
  );

  final Duration fast;
  final Duration medium;
  final Duration slow;
  final Curve standardCurve;
  final Curve enterCurve;

  /// Resolves [full] to [Duration.zero] when the platform requests reduced motion.
  Duration resolve(BuildContext context, Duration full) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : full;

  @override
  WashiMotion copyWith({
    Duration? fast,
    Duration? medium,
    Duration? slow,
    Curve? standardCurve,
    Curve? enterCurve,
  }) {
    return WashiMotion(
      fast: fast ?? this.fast,
      medium: medium ?? this.medium,
      slow: slow ?? this.slow,
      standardCurve: standardCurve ?? this.standardCurve,
      enterCurve: enterCurve ?? this.enterCurve,
    );
  }

  @override
  WashiMotion lerp(ThemeExtension<WashiMotion>? other, double t) {
    if (other is! WashiMotion) return this;
    return t < 0.5 ? this : other;
  }
}

/// Centralized event-to-haptic intensity map (never scatter raw HapticFeedback calls in widgets).
@immutable
class WashiHaptics extends ThemeExtension<WashiHaptics> {
  const WashiHaptics({
    this.select,
    this.commit,
    this.reject,
    this.success,
  });

  static const standard = WashiHaptics(
    select: HapticFeedback.selectionClick,
    commit: HapticFeedback.lightImpact,
    reject: HapticFeedback.lightImpact,
    success: HapticFeedback.mediumImpact,
  );

  final Future<void> Function()? select;
  final Future<void> Function()? commit;
  final Future<void> Function()? reject;
  final Future<void> Function()? success;

  /// Fires a single haptic slot when [enabled] is true.
  void fire(Future<void> Function()? slot, {required bool enabled}) {
    if (!enabled || slot == null) return;
    unawaited(slot());
  }

  @override
  WashiHaptics copyWith({
    Future<void> Function()? select,
    Future<void> Function()? commit,
    Future<void> Function()? reject,
    Future<void> Function()? success,
  }) {
    return WashiHaptics(
      select: select ?? this.select,
      commit: commit ?? this.commit,
      reject: reject ?? this.reject,
      success: success ?? this.success,
    );
  }

  @override
  WashiHaptics lerp(ThemeExtension<WashiHaptics>? other, double t) {
    if (other is! WashiHaptics) return this;
    return t < 0.5 ? this : other;
  }
}

/// Convenience accessors for Washi theme extensions from [BuildContext].
extension WashiThemeX on BuildContext {
  WashiColors get washi {
    final ext = Theme.of(this).extension<WashiColors>();
    assert(ext != null, 'WashiColors missing. Build ThemeData via WashiTheme.');
    return ext ?? WashiColors.light;
  }

  WashiMotion get washiMotion =>
      Theme.of(this).extension<WashiMotion>() ?? WashiMotion.standard;

  WashiHaptics get washiHaptics =>
      Theme.of(this).extension<WashiHaptics>() ?? WashiHaptics.standard;
}
