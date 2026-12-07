import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:koto_live/features/live_session/data/studio_audio_enhancer.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';

Uint8List _sinePcm16({
  required int samples,
  required double amplitude,
  double freqHz = 300,
}) {
  final out = Uint8List(samples * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < samples; i++) {
    final s = amplitude * math.sin(2 * math.pi * freqHz * i / 16000.0);
    bd.setInt16(
      i * 2,
      (s * 32767.0).round().clamp(-32768, 32767),
      Endian.little,
    );
  }
  return out;
}

double _rmsOf(Uint8List pcm16, int startSample, int endSample) {
  final bd = ByteData.sublistView(pcm16);
  var sumSq = 0.0;
  for (var i = startSample; i < endSample; i++) {
    final s = bd.getInt16(i * 2, Endian.little) / 32768.0;
    sumSq += s * s;
  }
  return math.sqrt(sumSq / math.max(1, endSample - startSample));
}

void main() {
  group('StudioAudioEnhancer', () {
    test(
      'boosts quiet distant voice while taming loud speaker in the same recording',
      () {
        // 1s loud voice (0.80) + 1s silence + 1s very soft voice (0.02)
        const sec = 16000;
        final loud = _sinePcm16(samples: sec, amplitude: 0.80);
        final silence = Uint8List(sec * 2);
        final soft = _sinePcm16(samples: sec, amplitude: 0.02);

        final combined = Uint8List(sec * 3 * 2)
          ..setRange(0, sec * 2, loud)
          ..setRange(sec * 2, sec * 4, silence)
          ..setRange(sec * 4, sec * 6, soft);

        final enhanced = StudioAudioEnhancer.enhancePcm16(
          combined,
          profile: AudioEnhanceProfile.maxQuietVoice,
        );
        expect(enhanced.length, combined.length);

        final loudBefore = _rmsOf(combined, 4000, 14000);
        final softBefore = _rmsOf(combined, sec * 2 + 4000, sec * 2 + 14000);

        final loudAfter = _rmsOf(enhanced, 4000, 14000);
        final silenceAfter = _rmsOf(enhanced, sec + 6000, sec + 14000);
        final softAfter = _rmsOf(enhanced, sec * 2 + 6000, sec * 2 + 14000);

        // Soft voice is strongly boosted (at least 6x louder) and now comparable to loud speaker
        expect(softAfter, greaterThan(softBefore * 6.0));
        // Loud speaker is leveled down instead of blowing out/clipping
        expect(loudAfter, lessThan(loudBefore));
        // Silence remains near zero (noise gate prevents amplifying room hiss)
        expect(silenceAfter, lessThan(0.01));
      },
    );

    test('handles empty input cleanly without throwing', () {
      expect(StudioAudioEnhancer.enhancePcm16(Uint8List(0)), isEmpty);
    });
  });

  group('NLP Discourse Line-Break Segmentation', () {
    test(
      'separates JLPT/tutorial question headers and numbered options onto new lines',
      () {
        final en = TranscriptFormatter.formatStructuredEn(
          'Question 1. What will the man do first? 1. Call the office. 2. Send the email. 3. Check the schedule.',
        );
        expect(
          en,
          contains(
            'Question 1. What will the man do first?\n1. Call the office.\n2. Send the email.\n3. Check the schedule.',
          ),
        );

        final jp = TranscriptFormatter.formatStructuredJp(
          '\u554f\u984c1\u3002\u7537\u306e\u4eba\u306f\u307e\u305a\u4f55\u3092\u3057\u307e\u3059\u304b\u30021\u756a\u3001\u96fb\u8a71\u3059\u308b\u30022\u756a\u3001\u30e1\u30fc\u30eb\u3092\u9001\u308b\u3002',
        );
        expect(jp.split('\n').length, 3);
        expect(jp, contains('\n1\u756a'));
        expect(jp, contains('\n2\u756a'));
      },
    );

    test('inserts newline across long speaker pauses (>= 2.2s)', () {
      final merged = TranscriptFormatter.appendMergingSpeaker(
        const [
          ConversationTurn(
            speaker: 'Speaker 1',
            startSec: 0,
            endSec: 4,
            jpText: '\u3053\u308c\u306f\u4f8b\u984c\u3067\u3059\u3002',
            enText: 'This is an example.',
          ),
        ],
        const [
          ConversationTurn(
            speaker: 'Speaker 1',
            startSec: 7.5,
            endSec: 10,
            jpText: '\u6b21\u306b\u9032\u307f\u307e\u3059\u3002',
            enText: 'Now moving to the next point.',
          ),
        ],
      );
      expect(merged.length, 1);
      expect(
        merged.first.enText,
        'This is an example.\nNow moving to the next point.',
      );
    });
  });
}
