import 'package:flutter/foundation.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';

/// Immutable UI state for the Live Studio recording and translation screen.
@immutable
class LiveSessionState {
  const LiveSessionState({
    this.isRecording = false,
    this.isPaused = false,
    this.isTranslating = false,
    this.isSaving = false,
    this.audioLevel = 0,
    this.elapsedSeconds = 0,
    this.turns = const [],
    this.inputDevices = const [],
    this.selectedDeviceId,
    this.statusMessage = 'Ready to listen — meetings, YouTube, or movies.',
    this.errorMessage,
  });

  final bool isRecording;
  final bool isPaused;
  final bool isTranslating;
  final bool isSaving;
  final double audioLevel;
  final int elapsedSeconds;
  final List<ConversationTurn> turns;
  final List<AudioInputOption> inputDevices;
  final String? selectedDeviceId;
  final String statusMessage;
  final String? errorMessage;

  int get speakerCount => turns.map((t) => t.speaker).toSet().length;

  /// Precomputed formatted elapsed duration (`MM:SS` or `HH:MM:SS`).
  String get formattedElapsed =>
      TranscriptFormatter.formatTimestamp(elapsedSeconds.toDouble());

  LiveSessionState copyWith({
    bool? isRecording,
    bool? isPaused,
    bool? isTranslating,
    bool? isSaving,
    double? audioLevel,
    int? elapsedSeconds,
    List<ConversationTurn>? turns,
    List<AudioInputOption>? inputDevices,
    String? selectedDeviceId,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LiveSessionState(
      isRecording: isRecording ?? this.isRecording,
      isPaused: isPaused ?? this.isPaused,
      isTranslating: isTranslating ?? this.isTranslating,
      isSaving: isSaving ?? this.isSaving,
      audioLevel: audioLevel ?? this.audioLevel,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      turns: turns ?? this.turns,
      inputDevices: inputDevices ?? this.inputDevices,
      selectedDeviceId: selectedDeviceId ?? this.selectedDeviceId,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
