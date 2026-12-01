import 'package:flutter/widgets.dart';

/// Material 3 window size classes used across Koto Live for constraint-driven adaptive layouts.
enum WindowSizeClass {
  /// Phones in portrait (`< 600` logical px).
  compact,

  /// Large phones in landscape / small tablets / narrow desktop windows (`600–839` logical px).
  medium,

  /// Tablets / standard desktop windows (`840–1199` logical px).
  expanded,

  /// Wide desktop displays (`>= 1200` logical px).
  large,
}

/// Resolves [WindowSizeClass] from an available logical [width].
WindowSizeClass windowSizeClassForWidth(double width) => switch (width) {
  < 600 => WindowSizeClass.compact,
  < 840 => WindowSizeClass.medium,
  < 1200 => WindowSizeClass.expanded,
  _ => WindowSizeClass.large,
};

/// Reads the current window [WindowSizeClass] using [MediaQuery.sizeOf] for narrow rebuilds.
WindowSizeClass windowSizeClassOf(BuildContext context) =>
    windowSizeClassForWidth(MediaQuery.sizeOf(context).width);

extension WindowSizeClassX on WindowSizeClass {
  bool get isCompact => this == WindowSizeClass.compact;
  bool get isMediumOrWider => this != WindowSizeClass.compact;
  bool get isExpandedOrWider =>
      this == WindowSizeClass.expanded || this == WindowSizeClass.large;
}
