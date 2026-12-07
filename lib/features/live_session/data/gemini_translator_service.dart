import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/core/utils/hallucination_guard.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';

/// Injectable translation service interface (faked in tests).
abstract interface class TranslatorService {
  Future<Result<String, TranslationFailure>> testConnection(
    AppSettings settings,
  );

  Future<Result<List<ConversationTurn>, TranslationFailure>>
  translateAudioChunk({
    required Uint8List wavBytes,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    required List<String> recentContext,
    String? detectedSpeaker,
  });

  /// Fast text-only translation used for finalized lines from `gemini-3.5-transcribe-live`.
  Future<Result<List<ConversationTurn>, TranslationFailure>> translateTextLine({
    required String verbatimText,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    required List<String> recentContext,
  });

  Future<Result<String, TranslationFailure>> summarizeConversation({
    required List<ConversationTurn> turns,
    required AppSettings settings,
  });
}

/// Cross-platform REST client supporting both Vertex AI (Google Cloud credits) and AI Studio.
class GeminiTranslatorService implements TranslatorService {
  GeminiTranslatorService({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  Uri _endpointUri(AppSettings settings, {String? modelOverride}) {
    final model = Uri.encodeComponent((modelOverride ?? settings.model).trim());
    final key = Uri.encodeQueryComponent(settings.apiKey.trim());
    if (settings.useVertexAi) {
      return Uri.parse(
        'https://aiplatform.googleapis.com/v1/publishers/google/models/$model:generateContent?key=$key',
      );
    }
    return Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$key',
    );
  }

  Future<Result<String, TranslationFailure>> _postGenerateContent({
    required AppSettings settings,
    required Map<String, dynamic> body,
    String? modelOverride,
  }) async {
    if (!settings.hasApiKey) {
      return const Err(
        TranslationFailure(
          code: 'missing_key',
          message:
              'API key is missing. Open Settings and paste your Vertex AI or Gemini key.',
        ),
      );
    }

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _http
            .post(
              _endpointUri(settings, modelOverride: modelOverride),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 45));

        if (response.statusCode < 200 || response.statusCode >= 300) {
          return Err(_mapHttpError(response.statusCode, response.body));
        }

        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          return const Err(
            TranslationFailure(
              code: 'bad_json',
              message: 'Unexpected API response format.',
            ),
          );
        }

        final candidates = decoded['candidates'] as List<dynamic>? ?? const [];
        if (candidates.isEmpty) return const Ok('');
        final first = candidates.first as Map<String, dynamic>;
        final content = first['content'] as Map<String, dynamic>?;
        final parts = content?['parts'] as List<dynamic>? ?? const [];
        final text = parts
            .whereType<Map<String, dynamic>>()
            .map((p) => p['text'] as String? ?? '')
            .join()
            .trim();
        return Ok(text);
      } on TimeoutException {
        if (attempt == 0) continue;
        return Err(
          TranslationFailure(
            code: 'timeout',
            message:
                'Model (${modelOverride ?? settings.model}) timed out. Try gemini-3.5-flash-lite in Settings.',
          ),
        );
      } on Exception {
        if (attempt == 0) continue;
        return const Err(
          TranslationFailure(
            code: 'network',
            message:
                'Could not reach Google servers. Check your internet connection, VPN, or firewall and try again.',
          ),
        );
      }
    }
    return const Err(
      TranslationFailure(
        code: 'network',
        message: 'Request failed after retry.',
      ),
    );
  }

  static TranslationFailure _mapHttpError(int status, String body) {
    final lower = body.toLowerCase();
    if (status == 402 || lower.contains('prepayment credits')) {
      return const TranslationFailure(
        code: 'payment_required',
        message:
            'Your key works, but this AI Studio project has 0 prepay balance left. Create a fresh free-tier key in a new project at aistudio.google.com/apikey, or enable Vertex AI if using Google Cloud credits.',
      );
    }
    if (status == 403 && lower.contains('endpoints.predict')) {
      return const TranslationFailure(
        code: 'iam_missing',
        message:
            'Your Vertex AI key reached Google Cloud, but its service account needs permission. In Cloud Console -> IAM, grant "Agent Platform user" (roles/aiplatform.user) to that service account, wait 20 seconds, and test again.',
      );
    }
    if (status == 403 && lower.contains('blocked')) {
      return const TranslationFailure(
        code: 'api_restricted',
        message:
            'This key has API restrictions blocking audio requests. Open Credentials in Cloud Console and allow "Agent Platform API" (or use a free AIza... key from aistudio.google.com/apikey).',
      );
    }
    if (status == 403 && lower.contains('disabled')) {
      return const TranslationFailure(
        code: 'api_disabled',
        message:
            'Vertex AI / Agent Platform API is disabled on this Google Cloud project. Enable it in Cloud Console -> APIs & Services, or switch to a free AIza... key.',
      );
    }
    if (status == 401 || status == 403) {
      return TranslationFailure(
        code: 'auth_denied',
        message:
            'Your key was rejected ($status). Make sure you copied the full key and matched Vertex AI vs. AI Studio mode.',
      );
    }
    if (status == 404) {
      return const TranslationFailure(
        code: 'model_not_found',
        message:
            'Selected model is not enabled on this endpoint. Switch the Model dropdown to "gemini-3.5-flash-lite" and test again.',
      );
    }
    if (status == 429) {
      return const TranslationFailure(
        code: 'rate_limit',
        message:
            'Your key is valid, but you hit the temporary speed limit (429). Wait about 30 seconds or switch to "gemini-3.5-flash-lite".',
      );
    }
    return TranslationFailure(
      code: 'http_$status',
      message:
          'The translation server returned HTTP $status. Please try again in a moment.',
    );
  }

  @override
  Future<Result<String, TranslationFailure>> testConnection(
    AppSettings settings,
  ) async {
    final res = await _postGenerateContent(
      settings: settings,
      body: {
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': 'Reply with OK only.'},
            ],
          },
        ],
      },
    );
    return switch (res) {
      Ok(:final value) => Ok(
        'Connected via ${settings.useVertexAi ? 'Vertex AI' : 'AI Studio'} (${settings.model}): ${value.isEmpty ? 'OK' : value}',
      ),
      Err(:final failure) => Err(failure),
    };
  }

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
    // High-Accuracy 2-Step Pipeline (Whisper-inspired + WeSpeaker Voiceprints):
    // Step 1: Dedicated speech-to-text (`gemini-3.5-transcribe`) captures verbatim speech
    //         (including regional dialects like Kansai-ben over drama BGM).
    // Step 2: Audio-grounded contextual LLM translates verified transcript to natural target
    //         language while honoring the local WeSpeaker voiceprint (`Speaker 1..10+`).
    if (settings.highAccuracyMode && settings.useVertexAi) {
      final twoStep = await _translateTwoStep(
        wavBytes: wavBytes,
        startSec: startSec,
        endSec: endSec,
        settings: settings,
        knownSpeakers: knownSpeakers,
        recentContext: recentContext,
        detectedSpeaker: detectedSpeaker,
      );
      if (twoStep != null) return twoStep;
    }

    return _translateSingleStep(
      wavBytes: wavBytes,
      startSec: startSec,
      endSec: endSec,
      settings: settings,
      knownSpeakers: knownSpeakers,
      detectedSpeaker: detectedSpeaker,
    );
  }

  Future<Result<List<ConversationTurn>, TranslationFailure>?>
  _translateTwoStep({
    required Uint8List wavBytes,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    required List<String> recentContext,
    String? detectedSpeaker,
  }) async {
    final srcLang = settings.sourceLanguage;
    final langHint = srcLang == 'Auto-Detect'
        ? 'the spoken language'
        : '$srcLang (including regional dialects, slang, or casual speech)';

    // Step 1: Dedicated verbatim ASR with Whisper-style temperature fallback on repetition
    String? verbatim;
    for (final temp in const [0.0, 0.25]) {
      final asrRes = await _postGenerateContent(
        settings: settings,
        modelOverride: 'gemini-3.5-transcribe',
        body: {
          'contents': [
            {
              'role': 'user',
              'parts': [
                {
                  'text':
                      'Transcribe ONLY the spoken human words in $langHint verbatim. '
                      'Include speech even over background music. If there is no speech, output empty text.',
                },
                {
                  'inlineData': {
                    'mimeType': 'audio/wav',
                    'data': base64Encode(wavBytes),
                  },
                },
              ],
            },
          ],
          'generationConfig': {'temperature': temp},
        },
      );

      switch (asrRes) {
        case Err(:final failure):
          // Fall back to single-step if transcribe model isn't enabled on this project
          if (failure.code == 'http_404' || failure.code == 'auth_denied') {
            return null;
          }
          return Err(failure);
        case Ok(:final value):
          final cleaned = value.trim();
          if (cleaned.isEmpty) return const Ok([]);
          if (HallucinationGuard.isRepetitiveHallucination(cleaned)) {
            continue; // Retry at higher temperature like Whisper decode_with_fallback
          }
          verbatim = cleaned;
      }
      break;
    }

    if (verbatim == null || verbatim.isEmpty) return const Ok([]);

    // Step 2: Audio-grounded, voiceprint-aware natural translation
    final dstLang = settings.targetLanguage;
    final glossary = settings.glossary.trim();
    final voiceRule = detectedSpeaker != null
        ? 'DIARIZATION (CRITICAL): Listen closely to voice pitch, gender, timbre, and conversational turn-taking in the attached audio clip. '
              'If multiple people speak in this clip (e.g. video dialogue or back-and-forth), you MUST split into separate JSON turns with distinct labels ("Speaker 1", "Speaker 2", "Speaker 3", ...). '
              'If only ONE person speaks throughout this clip, local voiceprint suggests "$detectedSpeaker" -- use it ONLY if the voice matches; if it sounds like a different person than the previous line, assign the next Speaker number.'
        : 'DIARIZATION (CRITICAL): Listen closely to voice pitch, gender, timbre, and conversational turn-taking in the attached audio clip. '
              'Assign distinct speaker labels ("Speaker 1", "Speaker 2", "Speaker 3", ...) whenever a different person speaks, splitting into separate turns inside the clip whenever speakers alternate.';

    final sysPrompt = StringBuffer()
      ..writeln(
        'You are an expert literary & technical translator ($srcLang -> $dstLang) and speaker diarization specialist.',
      )
      ..writeln(
        'You receive BOTH a verified verbatim transcript AND the original audio clip.',
      )
      ..writeln(voiceRule)
      ..writeln(
        '1. Keep the verified original text faithfully in "jp" (splitting by speaker whenever voices change in the audio).',
      )
      ..writeln(
        '2. Translate into natural, idiomatic $dstLang in "en", preserving regional dialect tone (e.g. Kansai-ben) and nuance.',
      )
      ..writeln(
        r'3. Preserve structure with \n line breaks before question headers (e.g. "問題1", "Question 1") and numbered options/steps ("1.", "2.", "3.", "4.", "1番", "2番").',
      )
      ..writeln(
        '4. Return ONLY valid JSON: {"has_speech": true, "turns": [{"speaker": "Speaker N", "jp": "...", "en": "..."}]}.',
      );
    if (glossary.isNotEmpty) {
      sysPrompt
        ..writeln()
        ..writeln('Domain Glossary:')
        ..writeln(glossary);
    }

    final userPrompt = StringBuffer();
    if (knownSpeakers.isNotEmpty) {
      userPrompt.writeln('Known speakers so far: ${knownSpeakers.join(', ')}.');
    }
    if (recentContext.isNotEmpty) {
      userPrompt
        ..writeln('Previous lines (context only, do NOT repeat):')
        ..writeln(recentContext.join('\n'));
    }
    userPrompt.writeln(
      'Verified verbatim transcript to align with the attached audio and translate:\n$verbatim',
    );

    final transRes = await _postGenerateContent(
      settings: settings,
      body: {
        'systemInstruction': {
          'parts': [
            {'text': sysPrompt.toString()},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': userPrompt.toString()},
              {
                'inlineData': {
                  'mimeType': 'audio/wav',
                  'data': base64Encode(wavBytes),
                },
              },
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.1,
          'thinkingConfig': {'thinkingLevel': 'LOW'},
        },
      },
    );

    return switch (transRes) {
      Err(:final failure) => Err(failure),
      Ok(:final value) => Ok(
        parseTurnsJson(
              value,
              startSec: startSec,
              endSec: endSec,
              defaultSpeaker: detectedSpeaker ?? 'Speaker 1',
            )
            .where(
              (t) => !HallucinationGuard.isRepetitiveHallucination(t.enText),
            )
            .toList(growable: false),
      ),
    };
  }

  Future<Result<List<ConversationTurn>, TranslationFailure>>
  _translateSingleStep({
    required Uint8List wavBytes,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    String? detectedSpeaker,
  }) async {
    final glossary = settings.glossary.trim();
    final srcLang = settings.sourceLanguage;
    final dstLang = settings.targetLanguage;
    final srcRule = srcLang == 'Auto-Detect'
        ? 'the spoken language as heard'
        : srcLang;

    final systemPrompt = StringBuffer()
      ..writeln(
        'You are a real-time professional live conversation transcriber and translator ($srcLang -> $dstLang).',
      )
      ..writeln(
        'You will receive a short audio clip from a meeting, YouTube video, or movie.',
      )
      ..writeln(
        'Dynamically identify distinct voices as "Speaker 1", "Speaker 2", "Speaker 3", etc.',
      )
      ..writeln(
        '- Reuse the same speaker label when the same voice continues speaking.',
      )
      ..writeln(
        '- Assign the next speaker number only when a clearly different voice speaks.',
      )
      ..writeln(
        '- If multiple people speak in this clip, split them into ordered items in "turns".',
      )
      ..writeln('Rules:')
      ..writeln(
        '1. Transcribe ONLY words clearly spoken in THIS exact audio clip in $srcRule into "jp".',
      )
      ..writeln(
        '2. Translate each turn accurately into natural $dstLang into "en".',
      )
      ..writeln(
        '3. NEVER guess, continue, or invent sentences that are not clearly audible in this clip.',
      )
      ..writeln(
        '4. If the clip is silence, background music, sound effects, applause, or unclear mumbling, return {"has_speech": false, "turns": []}.',
      )
      ..writeln(
        '5. Return ONLY valid JSON matching {"has_speech": true, "turns": [{"speaker": "Speaker N", "jp": "...", "en": "..."}]}.',
      );

    if (glossary.isNotEmpty) {
      systemPrompt
        ..writeln()
        ..writeln('Domain Glossary (prefer these translations):')
        ..writeln(glossary);
    }

    final userPrompt = StringBuffer();
    if (knownSpeakers.isNotEmpty) {
      userPrompt.writeln(
        'Speaker labels used so far: ${knownSpeakers.join(', ')}.',
      );
    }
    userPrompt.writeln(
      'Transcribe and translate ONLY what is clearly spoken in the attached audio clip as JSON.',
    );

    final res = await _postGenerateContent(
      settings: settings,
      body: {
        'systemInstruction': {
          'parts': [
            {'text': systemPrompt.toString()},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': userPrompt.toString()},
              {
                'inlineData': {
                  'mimeType': 'audio/wav',
                  'data': base64Encode(wavBytes),
                },
              },
            ],
          },
        ],
        'generationConfig': {'temperature': 0.0},
      },
    );

    return switch (res) {
      Err(:final failure) => Err(failure),
      Ok(:final value) => Ok(
        parseTurnsJson(value, startSec: startSec, endSec: endSec),
      ),
    };
  }

  @override
  Future<Result<String, TranslationFailure>> summarizeConversation({
    required List<ConversationTurn> turns,
    required AppSettings settings,
  }) async {
    if (turns.isEmpty) return const Ok('');
    final script = turns
        .map((t) => '[${t.speaker}] ${t.enText} (JP: ${t.jpText})')
        .join('\n');
    return _postGenerateContent(
      settings: settings,
      body: {
        'contents': [
          {
            'role': 'user',
            'parts': [
              {
                'text':
                    'Summarize this conversation concisely in English with:\n'
                    '1. Summary (2-3 sentences)\n'
                    '2. Key Points (bullets)\n'
                    '3. Action Items (if any)\n\nTranscript:\n$script',
              },
            ],
          },
        ],
      },
    );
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
    final cleaned = verbatimText.trim();
    if (cleaned.isEmpty ||
        HallucinationGuard.isRepetitiveHallucination(cleaned)) {
      return const Ok([]);
    }

    final srcLang = settings.sourceLanguage;
    final dstLang = settings.targetLanguage;
    final glossary = settings.glossary.trim();
    final sysPrompt = StringBuffer()
      ..writeln(
        'You are a fast, accurate real-time translator ($srcLang -> $dstLang).',
      )
      ..writeln(
        'Translate the live transcript line into natural, idiomatic $dstLang preserving dialect and tone.',
      )
      ..writeln(
        'Return ONLY valid JSON: {"has_speech": true, "turns": [{"speaker": "Speaker N", "jp": "...", "en": "..."}]}.',
      );
    if (glossary.isNotEmpty) {
      sysPrompt
        ..writeln()
        ..writeln('Domain Glossary:')
        ..writeln(glossary);
    }

    final userPrompt = StringBuffer();
    if (knownSpeakers.isNotEmpty) {
      userPrompt.writeln('Known speakers: ${knownSpeakers.join(', ')}.');
    }
    if (recentContext.isNotEmpty) {
      userPrompt
        ..writeln('Recent lines (context only):')
        ..writeln(recentContext.join('\n'));
    }
    userPrompt.writeln('Live transcript line to translate:\n$cleaned');

    final res = await _postGenerateContent(
      settings: settings,
      body: {
        'systemInstruction': {
          'parts': [
            {'text': sysPrompt.toString()},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': userPrompt.toString()},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.1,
          'thinkingConfig': {'thinkingLevel': 'LOW'},
        },
      },
    );

    return switch (res) {
      Err(:final failure) => Err(failure),
      Ok(:final value) => Ok(
        parseTurnsJson(value, startSec: startSec, endSec: endSec)
            .where(
              (t) => !HallucinationGuard.isRepetitiveHallucination(t.enText),
            )
            .toList(growable: false),
      ),
    };
  }

  /// Pure JSON parser for multi-speaker turn responses (unit-tested directly).
  static List<ConversationTurn> parseTurnsJson(
    String raw, {
    required double startSec,
    required double endSec,
    String defaultSpeaker = 'Speaker 1',
  }) {
    final trimmed = raw
        .trim()
        .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();
    if (trimmed.isEmpty) return const [];

    Map<String, dynamic>? parsed;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) parsed = decoded;
    } on FormatException {
      final match = RegExp(r'\{[\s\S]*\}').firstMatch(trimmed);
      if (match != null) {
        try {
          final decoded = jsonDecode(match.group(0)!);
          if (decoded is Map<String, dynamic>) parsed = decoded;
        } on FormatException {
          return const [];
        }
      }
    }

    if (parsed == null || parsed['has_speech'] != true) return const [];
    final rawTurns = parsed['turns'] as List<dynamic>? ?? const [];
    final out = <ConversationTurn>[];
    for (final item in rawTurns.whereType<Map<String, dynamic>>()) {
      final jp = (item['jp'] as String? ?? '').trim();
      final en = (item['en'] as String? ?? '').trim();
      if (jp.isEmpty && en.isEmpty) continue;
      final speaker = (item['speaker'] as String? ?? defaultSpeaker).trim();
      out.add(
        ConversationTurn(
          speaker: speaker.isEmpty ? defaultSpeaker : speaker,
          startSec: startSec,
          endSec: endSec,
          jpText: jp,
          enText: en,
        ),
      );
    }
    return List<ConversationTurn>.unmodifiable(out);
  }
}

final translatorServiceProvider = Provider<TranslatorService>(
  (ref) => GeminiTranslatorService(),
);
