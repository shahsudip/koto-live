import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';

/// Injectable translation service interface (faked in tests).
abstract interface class TranslatorService {
  Future<Result<String, TranslationFailure>> testConnection(AppSettings settings);

  Future<Result<List<ConversationTurn>, TranslationFailure>> translateAudioChunk({
    required Uint8List wavBytes,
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

  Uri _endpointUri(AppSettings settings) {
    final model = Uri.encodeComponent(settings.model.trim());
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
  }) async {
    if (!settings.hasApiKey) {
      return const Err(
        TranslationFailure(
          code: 'missing_key',
          message: 'API key is missing. Open Settings and paste your Vertex AI or Gemini key.',
        ),
      );
    }

    try {
      final response = await _http
          .post(
            _endpointUri(settings),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return Err(_mapHttpError(response.statusCode, response.body));
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const Err(
          TranslationFailure(code: 'bad_json', message: 'Unexpected API response format.'),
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
    } on Exception {
      return const Err(
        TranslationFailure(
          code: 'network',
          message:
              'Could not reach Google servers. Check your internet connection, VPN, or firewall and try again.',
        ),
      );
    }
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
      message: 'The translation server returned HTTP $status. Please try again in a moment.',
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
  Future<Result<List<ConversationTurn>, TranslationFailure>> translateAudioChunk({
    required Uint8List wavBytes,
    required double startSec,
    required double endSec,
    required AppSettings settings,
    required List<String> knownSpeakers,
    required List<String> recentContext,
  }) async {
    final glossary = settings.glossary.trim();
    final srcLang = settings.sourceLanguage;
    final dstLang = settings.targetLanguage;
    final srcRule = srcLang == 'Auto-Detect'
        ? 'the spoken language as heard'
        : srcLang;

    final systemPrompt = StringBuffer()
      ..writeln('You are a real-time professional live conversation transcriber and translator ($srcLang -> $dstLang).')
      ..writeln('You will receive a short audio clip from a meeting, YouTube video, or movie.')
      ..writeln('Dynamically identify distinct voices as "Speaker 1", "Speaker 2", "Speaker 3", etc.')
      ..writeln('- Reuse the same speaker label when the same voice continues speaking.')
      ..writeln('- Assign the next speaker number only when a clearly different voice speaks.')
      ..writeln('- If multiple people speak in this clip, split them into ordered items in "turns".')
      ..writeln('Rules:')
      ..writeln('1. Transcribe ONLY words clearly spoken in THIS exact audio clip in $srcRule into "jp".')
      ..writeln('2. Translate each turn accurately into natural $dstLang into "en".')
      ..writeln('3. NEVER guess, continue, or invent sentences that are not clearly audible in this clip.')
      ..writeln('4. If the clip is silence, background music, sound effects, applause, or unclear mumbling, return {"has_speech": false, "turns": []}.')
      ..writeln('5. Return ONLY valid JSON matching {"has_speech": true, "turns": [{"speaker": "Speaker 1", "jp": "...", "en": "..."}]}.');

    if (glossary.isNotEmpty) {
      systemPrompt
        ..writeln()
        ..writeln('Domain Glossary (prefer these translations):')
        ..writeln(glossary);
    }

    final userPrompt = StringBuffer();
    if (knownSpeakers.isNotEmpty) {
      userPrompt.writeln('Speaker labels used so far: ${knownSpeakers.join(', ')}.');
    }
    userPrompt.writeln('Transcribe and translate ONLY what is clearly spoken in the attached audio clip as JSON.');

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
          parseTurnsJson(
            value,
            startSec: startSec,
            endSec: endSec,
          ),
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
                'text': 'Summarize this conversation concisely in English with:\n'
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

  /// Pure JSON parser for multi-speaker turn responses (unit-tested directly).
  static List<ConversationTurn> parseTurnsJson(
    String raw, {
    required double startSec,
    required double endSec,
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
      final speaker = (item['speaker'] as String? ?? 'Speaker 1').trim();
      out.add(
        ConversationTurn(
          speaker: speaker.isEmpty ? 'Speaker 1' : speaker,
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
