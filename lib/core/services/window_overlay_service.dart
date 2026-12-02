import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Immutable UI state for desktop transparent mini-caption overlay mode.
@immutable
class OverlayModeState {
  const OverlayModeState({
    this.isMiniMode = false,
    this.opacity = 0.88,
  });

  final bool isMiniMode;
  final double opacity;

  OverlayModeState copyWith({bool? isMiniMode, double? opacity}) {
    return OverlayModeState(
      isMiniMode: isMiniMode ?? this.isMiniMode,
      opacity: opacity ?? this.opacity,
    );
  }
}

/// Controls native Windows transparency, always-on-top, dragging, and mini-caption mode.
class OverlayModeNotifier extends Notifier<OverlayModeState> {
  static const _channel = MethodChannel('dev.sudip.koto_live/window_overlay');

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  OverlayModeState build() => const OverlayModeState();

  Future<void> enterMiniMode() async {
    state = state.copyWith(isMiniMode: true);
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setMiniMode', true);
      await _channel.invokeMethod<bool>('setOpacity', state.opacity);
    } on Exception {
      // Non-fatal on unsupported hosts/tests.
    }
  }

  Future<void> exitMiniMode() async {
    state = state.copyWith(isMiniMode: false);
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setMiniMode', false);
    } on Exception {
      // Non-fatal on unsupported hosts/tests.
    }
  }

  Future<void> setOpacity(double value) async {
    final clamped = value.clamp(0.40, 1.0);
    state = state.copyWith(opacity: clamped);
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('setOpacity', clamped);
    } on Exception {
      // Non-fatal on unsupported hosts/tests.
    }
  }

  Future<void> startWindowDrag() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('startDrag');
    } on Exception {
      // Non-fatal on unsupported hosts/tests.
    }
  }
}

final overlayModeProvider =
    NotifierProvider<OverlayModeNotifier, OverlayModeState>(
      OverlayModeNotifier.new,
    );
