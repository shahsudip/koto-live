import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Local neural speaker voiceprint engine (WeSpeaker ResNet34 via sherpa_onnx).
///
/// Extracts a mathematical vocal fingerprint for each speech segment on CPU (~15 ms)
/// and matches it against all previously heard speakers (`Speaker 1`, `Speaker 2`,
/// `Speaker 3`, ...), remembering voices even when speakers leave and return later.
class SpeakerVoiceprintEngine {
  SpeakerVoiceprintEngine._(this._extractor, this._manager);

  static const _modelUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/speaker-recongition-models/wespeaker_en_voxceleb_resnet34_LM.onnx';
  static const _minSamplesForEmbedding =
      16000; // >= 1.0s of speech for reliable voiceprint
  static const _multiSpeakerCheckSamples =
      38400; // >= 2.4s: check if 2 voices share one clip
  static const _matchThreshold = 0.66;
  static const _sameClipSplitThreshold = 0.62;

  static bool _bindingsInitialized = false;
  final sherpa.SpeakerEmbeddingExtractor _extractor;
  final sherpa.SpeakerEmbeddingManager _manager;
  int _nextSpeakerNumber = 1;
  bool _disposed = false;

  /// Downloads (once, cached locally) and loads the WeSpeaker voiceprint model.
  /// Returns null gracefully if offline before the first download completes.
  static Future<SpeakerVoiceprintEngine?> tryCreate() async {
    try {
      if (!_bindingsInitialized) {
        sherpa.initBindings();
        _bindingsInitialized = true;
      }

      final supportDir = await getApplicationSupportDirectory();
      final modelFile = File(
        '${supportDir.path}${Platform.pathSeparator}wespeaker_voiceprint.onnx',
      );
      if (!modelFile.existsSync() ||
          modelFile.lengthSync() < 10 * 1024 * 1024) {
        final resp = await http
            .get(Uri.parse(_modelUrl))
            .timeout(const Duration(minutes: 2));
        if (resp.statusCode != 200 ||
            resp.bodyBytes.length < 10 * 1024 * 1024) {
          return null;
        }
        await modelFile.writeAsBytes(resp.bodyBytes, flush: true);
      }

      final extractor = sherpa.SpeakerEmbeddingExtractor(
        config: sherpa.SpeakerEmbeddingExtractorConfig(
          model: modelFile.path,
          debug: false,
        ),
      );
      final manager = sherpa.SpeakerEmbeddingManager(extractor.dim);
      return SpeakerVoiceprintEngine._(extractor, manager);
    } on Object {
      return null;
    }
  }

  Float32List? _extractEmbedding(Float32List slice) {
    if (slice.length < _minSamplesForEmbedding) return null;
    final stream = _extractor.createStream();
    try {
      stream
        ..acceptWaveform(samples: slice, sampleRate: 16000)
        ..inputFinished();
      if (!_extractor.isReady(stream)) return null;
      final embedding = _extractor.compute(stream);
      return embedding.isEmpty ? null : embedding;
    } on Object {
      return null;
    } finally {
      stream.free();
    }
  }

  static double _cosineSimilarity(Float32List a, Float32List b) {
    if (a.length != b.length || a.isEmpty) return 1;
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    final denom = math.sqrt(normA) * math.sqrt(normB);
    return denom > 1e-9 ? dot / denom : 0.0;
  }

  /// Identifies or registers a speaker (`Speaker 1`, `Speaker 2`, `Speaker 3`, ...)
  /// from a 16 kHz mono Float32 speech segment.
  /// Returns null when two distinct voices are detected inside the same clip so
  /// the audio-grounded LLM splits them freely without single-speaker bias.
  String? identifySpeaker(Float32List samples) {
    if (_disposed || samples.length < _minSamplesForEmbedding) {
      return null;
    }

    // For longer clips (>= 2.4s), check if first half and second half are different voices.
    if (samples.length >= _multiSpeakerCheckSamples) {
      final mid = samples.length ~/ 2;
      final embA = _extractEmbedding(Float32List.sublistView(samples, 0, mid));
      final embB = _extractEmbedding(Float32List.sublistView(samples, mid));
      if (embA != null && embB != null) {
        final sim = _cosineSimilarity(embA, embB);
        if (sim < _sameClipSplitThreshold) {
          return null;
        }
      }
    }

    final embedding = _extractEmbedding(samples);
    if (embedding == null) return null;

    final matched = _manager.search(
      embedding: embedding,
      threshold: _matchThreshold,
    );
    if (matched.isNotEmpty) {
      return matched;
    }

    final newLabel = 'Speaker ${_nextSpeakerNumber++}';
    _manager.add(name: newLabel, embedding: embedding);
    return newLabel;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _manager.free();
    _extractor.free();
  }
}
