import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koto_live/app.dart';
import 'package:koto_live/core/app_version.dart';
import 'package:koto_live/core/layout/window_size_class.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/core/utils/hallucination_guard.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:koto_live/features/live_session/data/gemini_translator_service.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/settings/data/settings_repository.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final bright = math.max(l1, l2);
  final dark = math.min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

void main() {
  group('TranscriptFormatter', () {
    test('merges consecutive same-speaker turns and splits on new speaker', () {
      const incoming = [
        ConversationTurn(
          speaker: 'Speaker 1',
          startSec: 26,
          endSec: 28,
          jpText: '\u7b2c1\u554f\u3002',
          enText: 'Question 1.',
        ),
        ConversationTurn(
          speaker: 'Speaker 1',
          startSec: 28,
          endSec: 30,
          jpText: '\u7d4c\u6e08\u6210\u9577\u3092',
          enText: 'Economic growth',
        ),
        ConversationTurn(
          speaker: 'Speaker 1',
          startSec: 30,
          endSec: 32,
          jpText:
              '\u3059\u308b\u653f\u7b56\u304c\u767a\u8868\u3055\u308c\u305f\u3002',
          enText: 'policies were announced.',
        ),
        ConversationTurn(
          speaker: 'Speaker 2',
          startSec: 33,
          endSec: 36,
          jpText: '\u627f\u77e5\u3057\u307e\u3057\u305f\u3002',
          enText: 'Understood.',
        ),
      ];

      final merged = TranscriptFormatter.appendMergingSpeaker(
        const [],
        incoming,
      );
      expect(merged.length, 2);
      expect(merged.first.speaker, 'Speaker 1');
      expect(
        merged.first.enText,
        'Question 1. Economic growth policies were announced.',
      );
      expect(
        merged.first.jpText,
        '\u7b2c1\u554f\u3002\u7d4c\u6e08\u6210\u9577\u3092\u3059\u308b\u653f\u7b56\u304c\u767a\u8868\u3055\u308c\u305f\u3002',
      );
      expect(merged.last.speaker, 'Speaker 2');
      expect(merged.last.enText, 'Understood.');
    });

    test('parses multi-speaker Gemini JSON cleanly', () {
      const sample = r'''
```json
{"has_speech": true, "turns": [
  {"speaker": "Speaker 1", "jp": "\u304a\u306f\u3088\u3046\u3054\u3056\u3044\u307e\u3059", "en": "Good morning."},
  {"speaker": "Speaker 2", "jp": "\u3088\u308d\u3057\u304f\u304a\u9858\u3044\u3057\u307e\u3059", "en": "Nice to meet you."}
]}
```''';
      final turns = GeminiTranslatorService.parseTurnsJson(
        sample,
        startSec: 1,
        endSec: 4,
      );
      expect(turns.length, 2);
      expect(turns[0].speaker, 'Speaker 1');
      expect(turns[1].speaker, 'Speaker 2');
    });

    test('encodes valid 44-byte RIFF WAV header for 16kHz mono PCM16', () {
      final pcm = Uint8List(3200);
      final wav = PcmVadChunker.encodeWav(pcm);
      expect(wav.length, 44 + 3200);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    });

    test('AppVersion.isNewer compares semantic versions accurately', () {
      expect(AppVersion.isNewer('v1.9.0'), isTrue);
      expect(AppVersion.isNewer('v2.0.0', localVersion: '1.9.9'), isTrue);
      expect(AppVersion.isNewer('v1.8.0'), isFalse);
      expect(AppVersion.isNewer('v1.7.9'), isFalse);
    });

    test(
      'HallucinationGuard detects repetitive loops while allowing normal speech',
      () {
        expect(
          HallucinationGuard.isRepetitiveHallucination(
            'The coming era will be even more so. The coming era will be even more so. '
            'The coming era will be even more so. The coming era will be even more so.',
          ),
          isTrue,
        );
        expect(
          HallucinationGuard.isRepetitiveHallucination(
            'What the heck, I am really in a bind here. I have been telling you since yesterday!',
          ),
          isFalse,
        );
      },
    );

    test(
      'PcmVadChunker catches soft quiet speech and boosts gain without triggering on silence',
      () {
        final vad = PcmVadChunker(
          silenceSec: 0.4,
          minSpeechSec: 0.3,
          rmsThreshold: 0.0035,
          minPeakThreshold: 0.010,
        );
        // Generate 0.5s of very quiet speech (amplitude 0.025, ~ -32 dBFS)
        const quietSamples = 8000;
        final quietPcm = Uint8List(quietSamples * 2);
        final bd = ByteData.sublistView(quietPcm);
        for (var i = 0; i < quietSamples; i++) {
          final v = (0.025 * 32767.0 * (i.isEven ? 1.0 : -1.0)).round();
          bd.setInt16(i * 2, v, Endian.little);
        }
        final silencePcm = Uint8List(quietSamples * 2);

        final (_, midChunk) = vad.feedPcm16(quietPcm, 0.5);
        expect(midChunk, isNull);
        final (_, emitted) = vad.feedPcm16(silencePcm, 1);
        expect(emitted, isNotNull);

        // Verify automatic gain boost amplified the quiet signal well above original 0.025
        final wavBd = ByteData.sublistView(emitted!.wavBytes, 44);
        var boostedPeak = 0;
        for (var i = 0; i < 4000; i++) {
          final a = wavBd.getInt16(i * 2, Endian.little).abs();
          if (a > boostedPeak) boostedPeak = a;
        }
        expect(boostedPeak, greaterThan(6000));
      },
    );
  });

  group('Design System & Adaptive Breakpoints', () {
    test(
      'WashiColors meet WCAG AA (4.5:1) for primary and secondary ink in light & dark',
      () {
        for (final palette in const [WashiColors.light, WashiColors.dark]) {
          expect(
            _contrastRatio(palette.inkPrimary, palette.paper),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(palette.inkPrimary, palette.paperElevated),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(palette.inkSecondary, palette.paper),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(palette.inkSecondary, palette.paperElevated),
            greaterThanOrEqualTo(4.5),
          );
        }
      },
    );

    test('WindowSizeClass maps Material 3 width breakpoints cleanly', () {
      expect(windowSizeClassForWidth(360), WindowSizeClass.compact);
      expect(windowSizeClassForWidth(600), WindowSizeClass.medium);
      expect(windowSizeClassForWidth(840), WindowSizeClass.expanded);
      expect(windowSizeClassForWidth(1280), WindowSizeClass.large);
    });

    test('AppSettings serializes hapticsEnabled and masks API key cleanly', () {
      final original = AppSettings.defaults().copyWith(
        apiKey: 'AIzaSyTest1234567890abcd5cXQ',
        hapticsEnabled: false,
      );
      final roundTrip = AppSettings.fromJson(original.toJson());
      expect(roundTrip, original);
      expect(roundTrip.maskedApiKey, '••••••••••••5cXQ');
      expect(roundTrip.compactLanguagePair, 'JP → EN');
      expect(roundTrip.canSwapLanguages, isTrue);
    });
  });

  testWidgets(
    'KotoLiveApp renders native Studio toolbar and opens Settings dialog',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: const KotoLiveApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Koto Live'), findsOneWidget);
      expect(find.text('Start Listening'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Translation Engine'), findsOneWidget);
    },
  );
}
