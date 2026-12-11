import 'package:flutter_test/flutter_test.dart';
import 'package:koto_live/features/settings/domain/api_key_inspector.dart';

void main() {
  group('ApiKeyInspector', () {
    test('detects Google AI Studio key as ready', () {
      final res = ApiKeyInspector.inspect(
        'AIzaSyD1234567890abcdefghijklmnopqrstuv',
      );
      expect(res.providerLabel, 'Google AI Studio');
      expect(res.canAttemptCall, isTrue);
      expect(res.severity, ApiKeySeverity.ready);
    });

    test('blocks Anthropic Claude key with clear human guidance', () {
      final res = ApiKeyInspector.inspect(
        'sk-ant-api03-abcdefghijklmnopqrstuvwxyz123456',
      );
      expect(res.canAttemptCall, isFalse);
      expect(res.severity, ApiKeySeverity.blocked);
      expect(res.headline, contains('Claude'));
      expect(res.steps, isNotEmpty);
    });

    test('blocks OpenAI and Groq keys with plain-English guidance', () {
      final openai = ApiKeyInspector.inspect(
        'sk-proj-abcdefghijklmnopqrstuvwxyz123456',
      );
      expect(openai.canAttemptCall, isFalse);
      expect(openai.severity, ApiKeySeverity.blocked);

      final groq = ApiKeyInspector.inspect(
        'gsk_abcdefghijklmnopqrstuvwxyz123456',
      );
      expect(groq.canAttemptCall, isFalse);
      expect(groq.severity, ApiKeySeverity.blocked);
    });

    test('auto-cleans GEMINI_API_KEY= prefix and surrounding quotes', () {
      final res = ApiKeyInspector.inspect(
        '  GEMINI_API_KEY="AIzaSyD1234567890abcdefghijklmnopqrstuv"  ',
      );
      expect(res.wasCleaned, isTrue);
      expect(res.cleanedKey, 'AIzaSyD1234567890abcdefghijklmnopqrstuv');
      expect(res.severity, ApiKeySeverity.ready);
    });

    test('warns on incomplete short key', () {
      final res = ApiKeyInspector.inspect('short_key');
      expect(res.canAttemptCall, isFalse);
      expect(res.severity, ApiKeySeverity.warning);
    });
  });
}
