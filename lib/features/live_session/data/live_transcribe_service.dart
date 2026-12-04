import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Event emitted by `gemini-3.5-transcribe-live` over WebSockets.
class LiveTranscriptEvent {
  const LiveTranscriptEvent({
    required this.text,
    required this.isFinal,
  });

  final String text;
  final bool isFinal;
}

/// Injectable real-time streaming transcription client (faked in tests).
abstract interface class LiveTranscribeClient {
  Stream<LiveTranscriptEvent> get events;
  bool get isConnected;

  /// Connects and completes setup for `gemini-3.5-transcribe-live`.
  /// Returns `true` when ready to receive 16 kHz PCM16 audio frames.
  Future<bool> connect({required String apiKey, String mode = 'smart'});

  /// Streams a 16 kHz mono PCM16 audio chunk.
  void sendAudioChunk(Uint8List pcm16Bytes);

  /// Sends Hybrid VAD `audioStreamEnd: true` when paused or speech stops.
  void sendAudioStreamEnd();

  /// Closes the WebSocket cleanly without disposing the controller.
  Future<void> disconnect();

  Future<void> dispose();
}

/// Official Gemini Live API (`v1beta`) raw WebSocket client for `gemini-3.5-transcribe-live`.
class GeminiLiveTranscribeClient implements LiveTranscribeClient {
  GeminiLiveTranscribeClient({
    WebSocketChannel Function(Uri uri)? channelFactory,
  }) : _channelFactory = channelFactory ?? WebSocketChannel.connect;

  static const String modelName = 'models/gemini-3.5-transcribe-live';

  final WebSocketChannel Function(Uri uri) _channelFactory;
  final StreamController<LiveTranscriptEvent> _eventCtrl =
      StreamController<LiveTranscriptEvent>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  bool _connected = false;
  bool _disposed = false;

  @override
  Stream<LiveTranscriptEvent> get events => _eventCtrl.stream;

  @override
  bool get isConnected => _connected;

  /// Builds the exact `v1beta` Live API WebSocket URI for an AI Studio (`AIza...`) key.
  static Uri buildEndpointUri(String apiKey) {
    return Uri.parse(
      'wss://generativelanguage.googleapis.com/ws/'
      'google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent'
      '?key=${Uri.encodeQueryComponent(apiKey.trim())}',
    );
  }

  /// Builds the official `setup` JSON payload for `gemini-3.5-transcribe-live`.
  static Map<String, Object?> buildSetupPayload({String mode = 'smart'}) {
    return {
      'setup': {
        'model': modelName,
        'generationConfig': {
          'responseModalities': ['TEXT'],
          'speechConfig': {'voiceConfig': <String, Object?>{}},
        },
        'inputAudioTranscription': {'mode': mode},
      },
    };
  }

  /// Builds a `realtimeInput.audio` payload for 16 kHz mono PCM16 audio.
  static Map<String, Object?> buildAudioChunkPayload(Uint8List pcm16Bytes) {
    return {
      'realtimeInput': {
        'audio': {
          'data': base64Encode(pcm16Bytes),
          'mimeType': 'audio/pcm;rate=16000',
        },
      },
    };
  }

  /// Parses a raw WebSocket server frame into a [LiveTranscriptEvent], if present.
  static LiveTranscriptEvent? parseServerFrame(dynamic raw) {
    final String text;
    if (raw is String) {
      text = raw;
    } else if (raw is List<int>) {
      text = utf8.decode(raw, allowMalformed: true);
    } else {
      return null;
    }
    if (text.trim().isEmpty) return null;

    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) return null;

    final serverContent = decoded['serverContent'];
    if (serverContent is! Map<String, dynamic>) return null;

    final finalNode = serverContent['inputTranscription'];
    if (finalNode is Map<String, dynamic>) {
      final finalText = (finalNode['text'] as String? ?? '').trim();
      if (finalText.isNotEmpty) {
        return LiveTranscriptEvent(text: finalText, isFinal: true);
      }
    }

    final interimNode = serverContent['interimInputTranscription'];
    if (interimNode is Map<String, dynamic>) {
      final interimText = (interimNode['text'] as String? ?? '').trim();
      if (interimText.isNotEmpty) {
        return LiveTranscriptEvent(text: interimText, isFinal: false);
      }
    }

    return null;
  }

  static bool isSetupCompleteFrame(dynamic raw) {
    try {
      final text = raw is String
          ? raw
          : (raw is List<int> ? utf8.decode(raw, allowMalformed: true) : '');
      if (text.isEmpty) return false;
      final decoded = jsonDecode(text);
      return decoded is Map<String, dynamic> &&
          decoded.containsKey('setupComplete');
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> connect({required String apiKey, String mode = 'smart'}) async {
    await disconnect();
    if (_disposed || apiKey.trim().isEmpty) return false;

    final setupCompleter = Completer<bool>();
    try {
      final channel = _channelFactory(buildEndpointUri(apiKey));
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 6));

      _sub = channel.stream.listen(
        (dynamic frame) {
          if (!setupCompleter.isCompleted && isSetupCompleteFrame(frame)) {
            _connected = true;
            setupCompleter.complete(true);
            return;
          }
          try {
            final evt = parseServerFrame(frame);
            if (evt != null && !_disposed) {
              _eventCtrl.add(evt);
            }
          } on Object {
            // Ignore malformed non-transcript frames cleanly.
          }
        },
        onError: (Object _) {
          _connected = false;
          if (!setupCompleter.isCompleted) {
            setupCompleter.complete(false);
          }
        },
        onDone: () {
          _connected = false;
          if (!setupCompleter.isCompleted) {
            setupCompleter.complete(false);
          }
        },
      );

      channel.sink.add(jsonEncode(buildSetupPayload(mode: mode)));

      final ok = await setupCompleter.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => false,
      );
      if (!ok) {
        await disconnect();
      }
      return ok;
    } on Object {
      await disconnect();
      return false;
    }
  }

  @override
  void sendAudioChunk(Uint8List pcm16Bytes) {
    if (!_connected || _channel == null || pcm16Bytes.isEmpty) return;
    try {
      _channel!.sink.add(jsonEncode(buildAudioChunkPayload(pcm16Bytes)));
    } on Object {
      _connected = false;
    }
  }

  @override
  void sendAudioStreamEnd() {
    if (!_connected || _channel == null) return;
    try {
      _channel!.sink.add(
        jsonEncode({
          'realtimeInput': {'audioStreamEnd': true},
        }),
      );
    } on Object {
      _connected = false;
    }
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    await _sub?.cancel();
    _sub = null;
    try {
      await _channel?.sink.close();
    } on Object {
      // Ignore close errors on teardown.
    }
    _channel = null;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await disconnect();
    await _eventCtrl.close();
  }
}

final liveTranscribeClientProvider = Provider<LiveTranscribeClient>((ref) {
  final client = GeminiLiveTranscribeClient();
  ref.onDispose(() {
    unawaited(client.dispose());
  });
  return client;
});
