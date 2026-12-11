import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koto_live/app.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/core/services/clock_provider.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:koto_live/features/live_session/data/gemini_translator_service.dart';
import 'package:koto_live/features/live_session/presentation/live_session_notifier.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/presentation/sessions_notifier.dart';
import 'package:koto_live/features/settings/data/settings_repository.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioCapture implements AudioCaptureService {
  final StreamController<CapturedAudioChunk> chunkCtrl =
      StreamController<CapturedAudioChunk>.broadcast();
  final StreamController<double> levelCtrl =
      StreamController<double>.broadcast();
  final StreamController<Uint8List> rawPcmCtrl =
      StreamController<Uint8List>.broadcast();
  bool started = false;
  bool paused = false;

  @override
  Stream<CapturedAudioChunk> get chunks => chunkCtrl.stream;

  @override
  Stream<double> get levels => levelCtrl.stream;

  @override
  Stream<Uint8List> get rawPcmStream => rawPcmCtrl.stream;

  @override
  Future<List<AudioInputOption>> listInputDevices() async => const [
    AudioInputOption(id: 'dev_1', label: 'Studio Mic'),
  ];

  @override
  Future<Result<void, AudioCaptureFailure>> start({String? deviceId}) async {
    started = true;
    paused = false;
    return const Ok(null);
  }

  @override
  Future<void> setPaused({required bool paused}) async {
    this.paused = paused;
  }

  @override
  Future<void> stop() async {
    started = false;
  }

  @override
  Uint8List? takeRecordedPcm() => null;

  @override
  Future<void> dispose() async {
    await chunkCtrl.close();
    await levelCtrl.close();
    await rawPcmCtrl.close();
  }
}

class _FakeTranslator implements TranslatorService {
  final List<Result<List<ConversationTurn>, TranslationFailure>> responses = [];

  @override
  Future<Result<String, TranslationFailure>> testConnection(
    AppSettings settings,
  ) async => const Ok('Connected via Google AI Studio');

  @override
  Future<Result<List<ConversationTurn>, TranslationFailure>>
  translateAudioChunk({
    required Uint8List wavBytes,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    required List<String> recentContext,
    String? detectedSpeaker,
  }) async {
    if (responses.isEmpty) return const Ok([]);
    return responses.removeAt(0);
  }

  @override
  Future<Result<List<ConversationTurn>, TranslationFailure>> translateTextLine({
    required String verbatimText,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    required List<String> recentContext,
  }) async {
    if (responses.isEmpty) return const Ok([]);
    return responses.removeAt(0);
  }

  @override
  Future<Result<String, TranslationFailure>> summarizeConversation({
    required List<ConversationTurn> turns,
    required AppSettings settings,
  }) async => const Ok('Executive Summary: Discussed economic growth policy.');
}

void main() {
  test(
    'LiveSessionNotifier merges same-speaker chunks, handles errors, and archives',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final fakeAudio = _FakeAudioCapture();
      final fakeTranslator = _FakeTranslator()
        ..responses.addAll([
          const Ok([
            ConversationTurn(
              speaker: 'Speaker 1',
              startSec: 1,
              endSec: 3,
              jpText: '\u7b2c1\u554f\u3002',
              enText: 'Question 1.',
            ),
          ]),
          const Ok([
            ConversationTurn(
              speaker: 'Speaker 1',
              startSec: 3,
              endSec: 5,
              jpText: '\u7d4c\u6e08\u6210\u9577\u3002',
              enText: 'Economic growth.',
            ),
          ]),
          const Err(
            TranslationFailure(
              code: 'rate_limit',
              message: 'Rate limit reached (429).',
            ),
          ),
          const Ok([
            ConversationTurn(
              speaker: 'Speaker 2',
              startSec: 6,
              endSec: 8,
              jpText: '\u4e86\u89e3\u3067\u3059\u3002',
              enText: 'Understood.',
            ),
          ]),
        ]);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(
            Clock.fixed(DateTime(2026, 12, 1, 10, 30)),
          ),
          audioCaptureServiceProvider.overrideWithValue(fakeAudio),
          translatorServiceProvider.overrideWithValue(fakeTranslator),
        ],
      );
      addTearDown(container.dispose);

      // 1. Missing key is rejected gracefully
      await container.read(liveSessionProvider.notifier).startRecording();
      expect(container.read(liveSessionProvider).isRecording, isFalse);
      expect(container.read(liveSessionProvider).errorMessage, isNotNull);

      // 2. Configure API key and start recording
      await container
          .read(settingsProvider.notifier)
          .updateSettings(
            AppSettings.defaults().copyWith(
              apiKey: 'AIzaSyTestKey12345678901234567890',
            ),
          );
      await container.read(liveSessionProvider.notifier).startRecording();
      expect(container.read(liveSessionProvider).isRecording, isTrue);

      // 3. Emit 4 audio chunks (2x Speaker 1, 1x error, 1x Speaker 2)
      final dummyWav = PcmVadChunker.encodeWav(Uint8List(320));
      fakeAudio.chunkCtrl.add(
        CapturedAudioChunk(startSec: 1, endSec: 3, wavBytes: dummyWav),
      );
      fakeAudio.chunkCtrl.add(
        CapturedAudioChunk(startSec: 3, endSec: 5, wavBytes: dummyWav),
      );
      fakeAudio.chunkCtrl.add(
        CapturedAudioChunk(startSec: 5, endSec: 6, wavBytes: dummyWav),
      );
      fakeAudio.chunkCtrl.add(
        CapturedAudioChunk(startSec: 6, endSec: 8, wavBytes: dummyWav),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final midState = container.read(liveSessionProvider);
      expect(midState.turns.length, 2);
      expect(midState.turns[0].speaker, 'Speaker 1');
      expect(midState.turns[0].enText, 'Question 1. Economic growth.');
      expect(midState.turns[1].speaker, 'Speaker 2');
      expect(midState.turns[1].enText, 'Understood.');

      // 4. Pause & resume
      await container.read(liveSessionProvider.notifier).togglePause();
      expect(container.read(liveSessionProvider).isPaused, isTrue);
      await container.read(liveSessionProvider.notifier).togglePause();
      expect(container.read(liveSessionProvider).isPaused, isFalse);

      // 5. Stop & Archive persists session with summary
      await container.read(liveSessionProvider.notifier).stopAndSave();
      final saved = container.read(sessionsProvider);
      expect(saved.length, 1);
      expect(saved.first.turns.length, 2);
      expect(saved.first.summary, contains('economic growth'));
    },
  );

  testWidgets(
    'Adaptive layout renders cleanly on Mobile, Tablet, and Desktop widths',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      for (final size in const [
        Size(390, 844), // Mobile (iPhone / Android)
        Size(768, 1024), // Tablet
        Size(1280, 800), // Desktop / Web
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              audioCaptureServiceProvider.overrideWithValue(
                _FakeAudioCapture(),
              ),
            ],
            child: const KotoLiveApp(),
          ),
        );
        await tester.pumpAndSettle();

        if (size.width < 600) {
          expect(find.text('Studio'), findsOneWidget);
          expect(find.text('Recordings'), findsOneWidget);
          expect(find.text('Tap to Listen'), findsOneWidget);
        } else {
          expect(find.text('Start Listening'), findsOneWidget);
          expect(find.byTooltip('Saved Sessions'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}
