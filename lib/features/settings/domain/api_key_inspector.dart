import 'package:flutter/foundation.dart';

/// Visual severity for an inspected API key in Settings.
enum ApiKeySeverity {
  ready,
  info,
  warning,
  blocked,
}

/// Immutable, pure inspection result for a user-pasted API key.
@immutable
class ApiKeyInspection {
  const ApiKeyInspection({
    required this.cleanedKey,
    required this.wasCleaned,
    required this.providerLabel,
    required this.suggestedUseVertexAi,
    required this.canAttemptCall,
    required this.severity,
    required this.headline,
    required this.guidance,
    required this.steps,
  });

  final String cleanedKey;
  final bool wasCleaned;
  final String providerLabel;
  final bool? suggestedUseVertexAi;
  final bool canAttemptCall;
  final ApiKeySeverity severity;
  final String headline;
  final String guidance;
  final List<String> steps;
}

/// Pure, instant client-side inspector that detects key type and explains fixes in plain English.
abstract final class ApiKeyInspector {
  /// Cleans common copy-paste accidents (whitespace, quotes, `GEMINI_API_KEY=`).
  static (String cleaned, bool changed) sanitize(String raw) {
    var out = raw.trim();
    if (out.toUpperCase().startsWith('GEMINI_API_KEY=')) {
      out = out.substring('GEMINI_API_KEY='.length).trim();
    } else if (out.toUpperCase().startsWith('API_KEY=')) {
      out = out.substring('API_KEY='.length).trim();
    }
    if ((out.startsWith('"') && out.endsWith('"')) ||
        (out.startsWith("'") && out.endsWith("'"))) {
      out = out.substring(1, out.length - 1).trim();
    }
    return (out, out != raw);
  }

  /// Inspects [rawInput] synchronously with zero network calls.
  static ApiKeyInspection inspect(String rawInput) {
    final (cleaned, wasCleaned) = sanitize(rawInput);

    if (cleaned.isEmpty || cleaned == 'your_gemini_api_key_here') {
      return ApiKeyInspection(
        cleanedKey: cleaned == 'your_gemini_api_key_here' ? '' : cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Not set',
        suggestedUseVertexAi: null,
        canAttemptCall: false,
        severity: ApiKeySeverity.info,
        headline: 'Paste an audio-capable Gemini or Vertex AI key',
        guidance:
            'Easiest setup (about 30 seconds, no credit card): grab a free Google AI Studio key starting with AIza...',
        steps: const [
          'Open aistudio.google.com/apikey in your browser.',
          'Click "Create API key" in a new Free Tier project.',
          'Paste the AIza... key above and tap Test Connection.',
        ],
      );
    }

    if (cleaned.startsWith('AIza')) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Google AI Studio',
        suggestedUseVertexAi: false,
        canAttemptCall: cleaned.length >= 25,
        severity: cleaned.length >= 25
            ? ApiKeySeverity.ready
            : ApiKeySeverity.warning,
        headline: cleaned.length >= 25
            ? 'Google AI Studio key detected — Vertex AI mode turned off automatically'
            : 'This AIza... key looks cut off',
        guidance: cleaned.length >= 25
            ? 'No Google Cloud Console or IAM setup needed. Tap Test Connection to verify.'
            : 'Google AI Studio keys are usually 39 characters long. Make sure you copied the full key.',
        steps: cleaned.length >= 25
            ? const []
            : const [
                'Go back to aistudio.google.com/apikey and click the Copy icon.',
                'Select all in the box above and paste the complete key.',
              ],
      );
    }

    if (cleaned.startsWith('AQ.')) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Google Vertex AI (Cloud Credits)',
        suggestedUseVertexAi: true,
        canAttemptCall: cleaned.length >= 25,
        severity: ApiKeySeverity.info,
        headline:
            'Google Cloud / Vertex AI key detected — Vertex AI mode enabled',
        guidance:
            'This key uses your Google Cloud billing credits. If Test Connection returns a 403 error, follow the 2 quick steps below.',
        steps: const [
          'Enable "Agent Platform API" (aiplatform.googleapis.com) in Google Cloud Console.',
          'In Cloud IAM, grant the "Agent Platform user" role (roles/aiplatform.user) to the key\'s service account.',
        ],
      );
    }

    if (cleaned.startsWith('sk-ant-')) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Anthropic Claude (Text-Only)',
        suggestedUseVertexAi: null,
        canAttemptCall: false,
        severity: ApiKeySeverity.blocked,
        headline: 'Claude keys cannot listen to live audio directly',
        guidance:
            'Anthropic Claude handles text brilliantly, but its API does not accept raw audio clips for live speech-to-text.',
        steps: const [
          'For live meetings, YouTube, and movies, get a free Google AI Studio key (AIza...) at aistudio.google.com/apikey.',
          'Paste the AIza... key here — no Cloud Console or credit card required.',
        ],
      );
    }

    if (cleaned.startsWith('sk-proj-') || cleaned.startsWith('sk-')) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'OpenAI / DeepSeek Key',
        suggestedUseVertexAi: null,
        canAttemptCall: false,
        severity: ApiKeySeverity.blocked,
        headline: 'This looks like an OpenAI or DeepSeek key',
        guidance:
            'Koto Live uses Gemini multimodal audio models so one fast call handles Japanese speech, English translation, and Speaker 1/2/3 detection together.',
        steps: const [
          'Get a free Google AI Studio key (starts with AIza...) at aistudio.google.com/apikey.',
          'Paste it above — the app switches to AI Studio mode automatically.',
        ],
      );
    }

    if (cleaned.startsWith('gsk_')) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Groq Key',
        suggestedUseVertexAi: null,
        canAttemptCall: false,
        severity: ApiKeySeverity.blocked,
        headline: 'Groq keys are not wired into this build yet',
        guidance:
            'This build connects directly to Google AI Studio (AIza...) or Vertex AI (AQ...) for single-step multi-speaker audio translation.',
        steps: const [
          'Create a free Gemini key (AIza...) at aistudio.google.com/apikey (~30 seconds).',
          'Paste it above and tap Test Connection.',
        ],
      );
    }

    if (cleaned.startsWith('ghp_') ||
        cleaned.startsWith('gho_') ||
        cleaned.startsWith('github_pat_') ||
        cleaned.startsWith('xai-')) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Unsupported Token',
        suggestedUseVertexAi: null,
        canAttemptCall: false,
        severity: ApiKeySeverity.blocked,
        headline: 'This looks like a GitHub or text-only token',
        guidance:
            'Live transcription requires an audio-capable Google AI Studio (AIza...) or Vertex AI (AQ...) API key.',
        steps: const [
          'Visit aistudio.google.com/apikey and click "Create API key".',
          'Paste the new AIza... key into the field above.',
        ],
      );
    }

    if (cleaned.length < 20) {
      return ApiKeyInspection(
        cleanedKey: cleaned,
        wasCleaned: wasCleaned,
        providerLabel: 'Incomplete Key',
        suggestedUseVertexAi: null,
        canAttemptCall: false,
        severity: ApiKeySeverity.warning,
        headline: 'This looks too short to be a complete API key',
        guidance:
            'Make sure you copied the entire key from start to finish without cutting off any characters.',
        steps: const [
          'Valid keys start with AIza... (Google AI Studio) or AQ... (Vertex AI).',
        ],
      );
    }

    return ApiKeyInspection(
      cleanedKey: cleaned,
      wasCleaned: wasCleaned,
      providerLabel: 'Unrecognized Format',
      suggestedUseVertexAi: null,
      canAttemptCall: true,
      severity: ApiKeySeverity.warning,
      headline: 'Unusual key prefix — you can still test it',
      guidance:
          'Google keys normally start with AIza... (AI Studio) or AQ... (Vertex AI). Tap Test Connection to check if this key is accepted.',
      steps: const [],
    );
  }
}
