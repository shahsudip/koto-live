import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/core/services/clock_provider.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:koto_live/features/live_session/data/gemini_translator_service.dart';
import 'package:koto_live/features/live_session/presentation/live_session_state.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:koto_live/features/sessions/presentation/sessions_notifier.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Single ViewModel coordinating live audio capture, dynamic multi-speaker translation, and archive saving.
class LiveSessionNotifier extends Notifier<LiveSessionState> {
  StreamSubscription<CapturedAudioChunk>? _chunkSub;
  StreamSubscription<double>? _levelSub;
  final List<CapturedAudioChunk> _pendingQueue = [];
  bool _processingQueue = false;
  final List<String> _knownSpeakers = [];
  final List<String> _recentContext = [];
  String _lastEmittedEn = '';
  String _lastEmittedJp = '';

  @override
  LiveSessionState build() {
    ref.onDispose(_cleanupStreams);
    unawaited(refreshDevices());
    return const LiveSessionState();
  }

  void _cleanupStreams() {
    unawaited(_chunkSub?.cancel());
    unawaited(_levelSub?.cancel());
    _chunkSub = null;
    _levelSub = null;
  }

  Future<void> refreshDevices() async {
    final devices = await ref.read(audioCaptureServiceProvider).listInputDevices();
    if (!ref.mounted) return;
    final current = state.selectedDeviceId;
    final validSelection = devices.any((d) => d.id == current)
        ? current
        : (devices.isNotEmpty ? devices.first.id : null);
    state = state.copyWith(
      inputDevices: devices,
      selectedDeviceId: validSelection,
    );
  }

  void selectDevice(String? deviceId) {
    state = state.copyWith(selectedDeviceId: deviceId);
  }

  void clearTranscript() {
    _knownSpeakers.clear();
    _recentContext.clear();
    _lastEmittedEn = '';
    _lastEmittedJp = '';
    state = state.copyWith(
      turns: const [],
      clearError: true,
      statusMessage: 'Transcript cleared.',
    );
  }

  Future<void> startRecording() async {
    final settings = ref.read(settingsProvider).settings;
    if (!settings.hasApiKey) {
      state = state.copyWith(
        errorMessage: 'Add your Vertex AI (AQ...) or Gemini API key in Settings first.',
      );
      return;
    }

    _knownSpeakers.clear();
    _recentContext.clear();
    _lastEmittedEn = '';
    _lastEmittedJp = '';
    _pendingQueue.clear();

    final audio = ref.read(audioCaptureServiceProvider);
    final started = await audio.start(deviceId: state.selectedDeviceId);
    if (!ref.mounted) return;

    switch (started) {
      case Err(:final failure):
        state = state.copyWith(errorMessage: failure.message);
        return;
      case Ok():
        break;
    }

    _cleanupStreams();
    _levelSub = audio.levels.listen((lvl) {
      if (!ref.mounted) return;
      state = state.copyWith(audioLevel: lvl);
    });
    _chunkSub = audio.chunks.listen((chunk) {
      _pendingQueue.add(chunk);
      unawaited(_drainQueue());
    });

    state = state.copyWith(
      isRecording: true,
      isPaused: false,
      turns: const [],
      clearError: true,
      statusMessage: 'Listening live...',
    );
  }

  Future<void> togglePause() async {
    if (!state.isRecording) return;
    final nextPaused = !state.isPaused;
    await ref.read(audioCaptureServiceProvider).setPaused(paused: nextPaused);
    if (!ref.mounted) return;
    state = state.copyWith(
      isPaused: nextPaused,
      statusMessage: nextPaused ? 'Paused.' : 'Listening live...',
    );
  }

  Future<void> stopAndSave() async {
    if (!state.isRecording) return;
    state = state.copyWith(
      isRecording: false,
      isPaused: false,
      isSaving: true,
      audioLevel: 0,
      statusMessage: 'Finishing translation and archiving session...',
    );

    await ref.read(audioCaptureServiceProvider).stop();
    await _drainQueue();
    _cleanupStreams();
    if (!ref.mounted) return;

    if (state.turns.isEmpty) {
      state = state.copyWith(
        isSaving: false,
        statusMessage: 'Stopped. No speech was detected.',
      );
      return;
    }

    final settings = ref.read(settingsProvider).settings;
    var summary = '';
    final summaryRes = await ref.read(translatorServiceProvider).summarizeConversation(
          turns: state.turns,
          settings: settings,
        );
    if (summaryRes case Ok(:final value)) {
      summary = value;
    }
    if (!ref.mounted) return;

    final now = ref.read(clockProvider).now();
    final id = now.millisecondsSinceEpoch.toString();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final title = 'Session ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} $hh:$mm';

    final session = MeetingSession(
      id: id,
      title: title,
      createdAt: now,
      turns: state.turns,
      summary: summary,
    );
    await ref.read(sessionsProvider.notifier).saveSession(session);
    if (!ref.mounted) return;

    state = state.copyWith(
      isSaving: false,
      statusMessage: 'Saved "$title" to Archive (${state.turns.length} speaker turns).',
    );
  }

  Future<void> _drainQueue() async {
    if (_processingQueue) return;
    _processingQueue = true;
    try {
      while (_pendingQueue.isNotEmpty && ref.mounted) {
        final chunk = _pendingQueue.removeAt(0);
        state = state.copyWith(
          isTranslating: true,
          statusMessage: 'Transcribing & translating...',
        );

        final settings = ref.read(settingsProvider).settings;
        final res = await ref.read(translatorServiceProvider).translateAudioChunk(
              wavBytes: chunk.wavBytes,
              startSec: chunk.startSec,
              endSec: chunk.endSec,
              settings: settings,
              knownSpeakers: List<String>.unmodifiable(_knownSpeakers),
              recentContext: List<String>.unmodifiable(_recentContext),
            );
        if (!ref.mounted) return;

        switch (res) {
          case Err(:final failure):
            state = state.copyWith(
              isTranslating: false,
              errorMessage: failure.message,
              statusMessage: state.isRecording ? 'Listening...' : 'Idle',
            );
          case Ok(:final value):
            final freshTurns = <ConversationTurn>[];
            for (final turn in value) {
              final normEn = turn.enText.trim().toLowerCase();
              final normJp = turn.jpText.trim();
              final isDupEn = normEn.isNotEmpty && normEn == _lastEmittedEn;
              final isDupJp = normJp.isNotEmpty && normJp == _lastEmittedJp;
              if (isDupEn || isDupJp) continue;
              _lastEmittedEn = normEn;
              _lastEmittedJp = normJp;
              if (!_knownSpeakers.contains(turn.speaker)) {
                _knownSpeakers.add(turn.speaker);
              }
              freshTurns.add(turn);
            }
            if (freshTurns.isNotEmpty) {
              final merged = TranscriptFormatter.appendMergingSpeaker(state.turns, freshTurns);
              state = state.copyWith(
                turns: merged,
                isTranslating: false,
                clearError: true,
                statusMessage: state.isRecording ? 'Listening live...' : 'Updated.',
              );
            } else {
              state = state.copyWith(
                isTranslating: false,
                statusMessage: state.isRecording ? 'Listening live...' : 'Idle',
              );
            }
        }
      }
    } finally {
      _processingQueue = false;
    }
  }
}

final liveSessionProvider =
    NotifierProvider<LiveSessionNotifier, LiveSessionState>(
  LiveSessionNotifier.new,
);
