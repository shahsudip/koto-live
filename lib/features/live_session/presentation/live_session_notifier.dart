import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/core/services/clock_provider.dart';
import 'package:koto_live/core/services/session_file_store_web.dart'
    if (dart.library.io) 'package:koto_live/core/services/session_file_store_io.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:koto_live/features/live_session/data/gemini_translator_service.dart';
import 'package:koto_live/features/live_session/data/live_transcribe_service.dart';
import 'package:koto_live/features/live_session/data/studio_audio_enhancer.dart';
import 'package:koto_live/features/live_session/presentation/live_session_state.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:koto_live/features/sessions/presentation/sessions_notifier.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Single ViewModel coordinating live audio capture, dynamic multi-speaker translation, and archive saving.
class LiveSessionNotifier extends Notifier<LiveSessionState> {
  StreamSubscription<CapturedAudioChunk>? _chunkSub;
  StreamSubscription<double>? _levelSub;
  StreamSubscription<Uint8List>? _rawPcmSub;
  StreamSubscription<LiveTranscriptEvent>? _liveEventSub;
  Timer? _elapsedTimer;
  final List<CapturedAudioChunk> _pendingQueue = [];
  final List<String> _pendingLiveTexts = [];
  bool _processingQueue = false;
  bool _processingLiveTexts = false;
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
    unawaited(_rawPcmSub?.cancel());
    unawaited(_liveEventSub?.cancel());
    _elapsedTimer?.cancel();
    _chunkSub = null;
    _levelSub = null;
    _rawPcmSub = null;
    _liveEventSub = null;
    _elapsedTimer = null;
  }

  void _startElapsedTicker() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!ref.mounted || !state.isRecording || state.isPaused) return;
      state = state.copyWith(elapsedSeconds: state.elapsedSeconds + 1);
    });
  }

  Future<void> refreshDevices() async {
    final devices = await ref
        .read(audioCaptureServiceProvider)
        .listInputDevices();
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

  void dismissError() {
    state = state.copyWith(clearError: true);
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

  void restoreTurns(List<ConversationTurn> turns) {
    _knownSpeakers
      ..clear()
      ..addAll(turns.map((t) => t.speaker).toSet());
    state = state.copyWith(
      turns: List<ConversationTurn>.unmodifiable(turns),
      clearError: true,
      statusMessage: 'Transcript restored.',
    );
  }

  Future<void> startRecording() async {
    final settings = ref.read(settingsProvider).settings;
    if (!settings.hasApiKey) {
      state = state.copyWith(
        errorMessage:
            'Add your Vertex AI (AQ...) or Gemini API key in Settings first.',
      );
      return;
    }

    _knownSpeakers.clear();
    _recentContext.clear();
    _lastEmittedEn = '';
    _lastEmittedJp = '';
    _pendingQueue.clear();
    _pendingLiveTexts.clear();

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

    // Attempt real-time WebSocket `gemini-3.5-transcribe-live` for AI Studio keys;
    // falls back automatically to Silero VAD + 2-Step REST for Vertex Express keys.
    var liveStreaming = false;
    final liveClient = ref.read(liveTranscribeClientProvider);
    if (!settings.useVertexAi && settings.apiKey.trim().startsWith('AIza')) {
      liveStreaming = await liveClient.connect(apiKey: settings.apiKey);
      if (!ref.mounted) return;
    }

    _cleanupStreams();
    _levelSub = audio.levels.listen((lvl) {
      if (!ref.mounted) return;
      state = state.copyWith(audioLevel: lvl);
    });

    if (liveStreaming) {
      _rawPcmSub = audio.rawPcmStream.listen((pcm) {
        if (!ref.mounted || state.isPaused) return;
        liveClient.sendAudioChunk(pcm);
      });
      _liveEventSub = liveClient.events.listen((evt) {
        if (!ref.mounted) return;
        if (!evt.isFinal) {
          state = state.copyWith(interimTranscript: evt.text);
          return;
        }
        state = state.copyWith(interimTranscript: '');
        _pendingLiveTexts.add(evt.text);
        unawaited(_drainLiveTextQueue());
      });
    } else {
      _chunkSub = audio.chunks.listen((chunk) {
        _pendingQueue.add(chunk);
        unawaited(_drainQueue());
      });
    }

    state = state.copyWith(
      isRecording: true,
      isPaused: false,
      isLiveStreaming: liveStreaming,
      elapsedSeconds: 0,
      interimTranscript: '',
      turns: const [],
      clearError: true,
      statusMessage: liveStreaming
          ? 'Live Transcribe streaming (gemini-3.5-transcribe-live)...'
          : 'Listening live...',
    );
    _startElapsedTicker();
  }

  Future<void> _drainLiveTextQueue() async {
    if (_processingLiveTexts) return;
    _processingLiveTexts = true;
    try {
      while (_pendingLiveTexts.isNotEmpty) {
        final line = _pendingLiveTexts.removeAt(0);
        if (!ref.mounted) return;
        state = state.copyWith(isTranslating: true);
        final nowSec = state.elapsedSeconds.toDouble();
        final res = await ref
            .read(translatorServiceProvider)
            .translateTextLine(
              verbatimText: line,
              startSec: math.max(0, nowSec - 2),
              endSec: nowSec,
              settings: ref.read(settingsProvider).settings,
              knownSpeakers: List<String>.unmodifiable(_knownSpeakers),
              recentContext: List<String>.unmodifiable(_recentContext),
            );
        if (!ref.mounted) return;
        switch (res) {
          case Err(:final failure):
            state = state.copyWith(
              isTranslating: false,
              errorMessage: failure.message,
            );
          case Ok(:final value):
            if (value.isNotEmpty) {
              for (final t in value) {
                if (!_knownSpeakers.contains(t.speaker)) {
                  _knownSpeakers.add(t.speaker);
                }
                _recentContext.add('[${t.speaker}] ${t.enText}');
                if (_recentContext.length > 6) _recentContext.removeAt(0);
              }
              final merged = TranscriptFormatter.appendMergingSpeaker(
                state.turns,
                value,
              );
              state = state.copyWith(
                turns: merged,
                isTranslating: false,
                clearError: true,
              );
            } else {
              state = state.copyWith(isTranslating: false);
            }
        }
      }
    } finally {
      _processingLiveTexts = false;
    }
  }

  Future<void> togglePause() async {
    if (!state.isRecording) return;
    final nextPaused = !state.isPaused;
    if (nextPaused && state.isLiveStreaming) {
      ref.read(liveTranscribeClientProvider).sendAudioStreamEnd();
    }
    await ref.read(audioCaptureServiceProvider).setPaused(paused: nextPaused);
    if (!ref.mounted) return;
    state = state.copyWith(
      isPaused: nextPaused,
      interimTranscript: nextPaused ? '' : state.interimTranscript,
      statusMessage: nextPaused
          ? 'Paused.'
          : (state.isLiveStreaming
                ? 'Live Transcribe streaming (gemini-3.5-transcribe-live)...'
                : 'Listening live...'),
    );
  }

  Future<void> stopAndSave() async {
    if (!state.isRecording) return;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    if (state.isLiveStreaming) {
      final liveClient = ref.read(liveTranscribeClientProvider)
        ..sendAudioStreamEnd();
      await liveClient.disconnect();
    }
    state = state.copyWith(
      isRecording: false,
      isPaused: false,
      isLiveStreaming: false,
      isSaving: true,
      audioLevel: 0,
      interimTranscript: '',
      statusMessage: 'Finishing translation and archiving session...',
    );

    await ref.read(audioCaptureServiceProvider).stop();
    final fullPcm = ref.read(audioCaptureServiceProvider).takeRecordedPcm();
    await _drainQueue();
    await _drainLiveTextQueue();
    _cleanupStreams();
    if (!ref.mounted) return;

    if (state.turns.isEmpty && (fullPcm == null || fullPcm.length < 16000)) {
      state = state.copyWith(
        isSaving: false,
        statusMessage: 'Stopped. No speech was detected.',
      );
      return;
    }

    final settings = ref.read(settingsProvider).settings;
    var summary = '';
    if (state.turns.isNotEmpty) {
      final summaryRes = await ref
          .read(translatorServiceProvider)
          .summarizeConversation(turns: state.turns, settings: settings);
      if (summaryRes case Ok(:final value)) {
        summary = value;
      }
    }
    if (!ref.mounted) return;

    final now = ref.read(clockProvider).now();
    final id = now.millisecondsSinceEpoch.toString();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final title =
        'Session ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} $hh:$mm';

    final fullWav = (fullPcm != null && fullPcm.length > 3200)
        ? PcmVadChunker.encodeWav(fullPcm)
        : null;

    var session = MeetingSession(
      id: id,
      title: title,
      createdAt: now,
      turns: state.turns,
      summary: summary,
    );
    final savedFolder = await saveSessionFilesToDisk(
      session: session,
      originalWavBytes: fullWav,
    );
    if (savedFolder != null) {
      session = session.copyWith(savedFolderPath: savedFolder);
    }
    await ref.read(sessionsProvider.notifier).saveSession(session);
    if (!ref.mounted) return;

    // Launch non-blocking Background Studio Enhancement pass over the uncut recording
    if (settings.highAccuracyMode &&
        fullPcm != null &&
        fullPcm.length >= 32000) {
      state = state.copyWith(
        isSaving: false,
        statusMessage:
            'Saved "$title". Enhancing accuracy from original audio in background...',
      );
      unawaited(_enhanceInBackground(session: session, fullPcm: fullPcm));
      return;
    }

    state = state.copyWith(
      isSaving: false,
      statusMessage:
          'Saved "$title" to Archive (${state.turns.length} speaker turns).',
    );
  }

  /// Re-enhances a previously saved session from its `original_audio.wav` using
  /// the selected acoustic profile (`Balanced`, `Max Quiet-Voice Boost`, or `Noisy Room`),
  /// saves `enhanced_audio.wav`, and regenerates the full multi-speaker script.
  Future<String> reEnhanceSavedSession(
    MeetingSession session, {
    AudioEnhanceProfile profile = AudioEnhanceProfile.maxQuietVoice,
  }) async {
    final settings = ref.read(settingsProvider).settings;
    if (!settings.hasApiKey) {
      return 'Add your Vertex AI or Gemini API key in Settings first.';
    }
    final rawPcm = await loadOriginalPcmFromDisk(session.savedFolderPath);
    if (rawPcm == null || rawPcm.length < 16000) {
      return 'Original audio file was not found on this device for "${session.title}".';
    }
    state = state.copyWith(
      statusMessage: 'Enhancing "${session.title}" with ${profile.label}...',
    );
    await _enhanceInBackground(
      session: session,
      fullPcm: rawPcm,
      profile: profile,
    );
    return 'Enhanced "${session.title}" (${profile.label}) and updated script.';
  }

  /// Processes the complete uncut original PCM audio through [StudioAudioEnhancer]
  /// (HPF + broadcast AGC + soft limiter so quiet & loud speakers are equally audible),
  /// saves `enhanced_audio.wav`, and upgrades the saved session in Archive automatically.
  Future<void> _enhanceInBackground({
    required MeetingSession session,
    required Uint8List fullPcm,
    AudioEnhanceProfile profile = AudioEnhanceProfile.balanced,
  }) async {
    try {
      const bytesPerSec = 16000 * 2;
      const windowBytes = bytesPerSec * 25;
      const stepBytes = bytesPerSec * 23; // 2s overlap for unbroken sentences

      final leveledPcm = StudioAudioEnhancer.enhancePcm16(
        fullPcm,
        profile: profile,
      );
      final enhancedWav = PcmVadChunker.encodeWav(leveledPcm);

      final enhancedTurns = <ConversationTurn>[];
      final speakers = <String>[];
      final contextLines = <String>[];

      for (var offset = 0; offset < leveledPcm.length; offset += stepBytes) {
        if (!ref.mounted) return;
        final end = math.min(offset + windowBytes, leveledPcm.length);
        if (end - offset < bytesPerSec) break;

        final slice = Uint8List.sublistView(leveledPcm, offset, end);
        var peakAbs = 0.0;
        final bd = ByteData.sublistView(slice);
        final count = slice.length ~/ 2;
        for (var i = 0; i < count; i++) {
          final a = (bd.getInt16(i * 2, Endian.little) / 32768.0).abs();
          if (a > peakAbs) peakAbs = a;
        }
        if (peakAbs < 0.015) continue;

        final wav = PcmVadChunker.encodeWav(slice);
        final res = await ref
            .read(translatorServiceProvider)
            .translateAudioChunk(
              wavBytes: wav,
              startSec: offset / bytesPerSec,
              endSec: end / bytesPerSec,
              settings: ref.read(settingsProvider).settings,
              knownSpeakers: List<String>.unmodifiable(speakers),
              recentContext: List<String>.unmodifiable(contextLines),
            );
        if (!ref.mounted) return;
        if (res case Ok(:final value)) {
          for (final t in value) {
            if (!speakers.contains(t.speaker)) speakers.add(t.speaker);
            contextLines.add('[${t.speaker}] ${t.enText}');
            if (contextLines.length > 6) contextLines.removeAt(0);
          }
          final merged = TranscriptFormatter.appendMergingSpeaker(
            enhancedTurns,
            value,
          );
          enhancedTurns
            ..clear()
            ..addAll(merged);
        }
      }

      if (enhancedTurns.isEmpty || !ref.mounted) return;

      var enhancedSummary = session.summary;
      final sumRes = await ref
          .read(translatorServiceProvider)
          .summarizeConversation(
            turns: enhancedTurns,
            settings: ref.read(settingsProvider).settings,
          );
      if (sumRes case Ok(:final value) when value.isNotEmpty) {
        enhancedSummary = value;
      }
      if (!ref.mounted) return;

      final upgraded = session.copyWith(
        turns: List<ConversationTurn>.unmodifiable(enhancedTurns),
        summary: enhancedSummary,
        isEnhanced: true,
      );
      await saveSessionFilesToDisk(
        session: upgraded,
        enhancedWavBytes: enhancedWav,
      );
      await ref.read(sessionsProvider.notifier).saveSession(upgraded);
      if (!ref.mounted) return;

      state = state.copyWith(
        turns: state.isRecording ? state.turns : upgraded.turns,
        statusMessage: 'Studio Enhancement complete for "${session.title}"!',
      );
    } on Object {
      // Never fail silently into a crash; live draft is already safely archived.
    }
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
        final res = await ref
            .read(translatorServiceProvider)
            .translateAudioChunk(
              wavBytes: chunk.wavBytes,
              startSec: chunk.startSec,
              endSec: chunk.endSec,
              settings: settings,
              knownSpeakers: List<String>.unmodifiable(_knownSpeakers),
              recentContext: List<String>.unmodifiable(_recentContext),
              detectedSpeaker: chunk.detectedSpeaker,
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
              final merged = TranscriptFormatter.appendMergingSpeaker(
                state.turns,
                freshTurns,
              );
              state = state.copyWith(
                turns: merged,
                isTranslating: false,
                clearError: true,
                statusMessage: state.isRecording
                    ? 'Listening live...'
                    : 'Updated.',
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
