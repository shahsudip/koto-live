import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koto_live/core/theme/washi_theme.dart';
import 'package:koto_live/features/live_session/data/live_transcribe_service.dart';
import 'package:koto_live/features/live_session/presentation/widgets/live_waveform_view.dart';

void main() {
  group('GeminiLiveTranscribeClient protocol', () {
    test('builds valid v1beta endpoint and smart setup payload', () {
      final uri = GeminiLiveTranscribeClient.buildEndpointUri('AIzaTestKey123');
      expect(uri.scheme, 'wss');
      expect(uri.host, 'generativelanguage.googleapis.com');
      expect(uri.queryParameters['key'], 'AIzaTestKey123');

      final setup = GeminiLiveTranscribeClient.buildSetupPayload();
      final inner = setup['setup']! as Map<String, Object?>;
      expect(inner['model'], 'models/gemini-3.5-transcribe-live');
      expect(
        (inner['inputAudioTranscription']! as Map<String, Object?>)['mode'],
        'smart',
      );
    });

    test('parses interim and finalized transcript frames (string & binary)', () {
      final interimRaw = jsonEncode({
        'serverContent': {
          'interimInputTranscription': {
            'text': '\u3053\u3093\u306b\u3061\u306f',
          },
        },
      });
      final interim = GeminiLiveTranscribeClient.parseServerFrame(interimRaw);
      expect(interim, isNotNull);
      expect(interim!.isFinal, isFalse);
      expect(interim.text, '\u3053\u3093\u306b\u3061\u306f');

      final finalBytes = utf8.encode(
        jsonEncode({
          'serverContent': {
            'inputTranscription': {
              'text':
                  '\u3053\u3093\u306b\u3061\u306f\u3001\u304a\u5143\u6c17\u3067\u3059\u304b\uff1f',
            },
          },
        }),
      );
      final finalized = GeminiLiveTranscribeClient.parseServerFrame(finalBytes);
      expect(finalized, isNotNull);
      expect(finalized!.isFinal, isTrue);
      expect(finalized.text, contains('\u304a\u5143\u6c17'));
    });

    test('detects setupComplete and encodes 16kHz PCM16 chunk payload', () {
      expect(
        GeminiLiveTranscribeClient.isSetupCompleteFrame('{"setupComplete":{}}'),
        isTrue,
      );
      final payload = GeminiLiveTranscribeClient.buildAudioChunkPayload(
        Uint8List.fromList([0, 1, 2, 3]),
      );
      final audio =
          (payload['realtimeInput']! as Map<String, Object?>)['audio']!
              as Map<String, Object?>;
      expect(audio['mimeType'], 'audio/pcm;rate=16000');
      expect(base64Decode(audio['data']! as String), [0, 1, 2, 3]);
    });
  });

  testWidgets(
    'LiveWaveformView handles active recording audioLevel ticks without crashing',
    (tester) async {
      double level = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: WashiTheme.light(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Column(
                  children: [
                    LiveWaveformView(
                      level: level,
                      isRecording: true,
                      isPaused: false,
                    ),
                    TextButton(
                      onPressed: () => setState(() => level += 0.15),
                      child: const Text('Tick'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      // Simulate 5 active audioLevel ticks while recording (regression test for fixed-length list crash)
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('Tick'));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
    },
  );
}
