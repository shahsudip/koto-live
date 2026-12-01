import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Neural Silero VAD (ONNX) speech segmenter for Windows & Android.
///
/// Separates real human speech from drama BGM, keyboard clicks, and room noise,
/// then applies soft-voice gain boost before emitting 16 kHz mono WAV chunks.
class SileroVadEngine {
  SileroVadEngine._(this._vad);

  static bool _bindingsInitialized = false;
  final sherpa.VoiceActivityDetector _vad;
  bool _disposed = false;

  /// Loads `assets/models/silero_vad.onnx` and initializes Silero VAD on CPU.
  /// Returns null if initialization fails so caller can fall back to energy VAD.
  static Future<SileroVadEngine?> tryCreate() async {
    try {
      if (!_bindingsInitialized) {
        sherpa.initBindings();
        _bindingsInitialized = true;
      }

      final supportDir = await getApplicationSupportDirectory();
      final modelFile = File('${supportDir.path}${Platform.pathSeparator}silero_vad.onnx');
      if (!modelFile.existsSync() || modelFile.lengthSync() < 100000) {
        final data = await rootBundle.load('assets/models/silero_vad.onnx');
        await modelFile.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }

      final config = sherpa.VadModelConfig(
        sileroVad: sherpa.SileroVadModelConfig(
          model: modelFile.path,
          threshold: 0.38,
          minSilenceDuration: 0.65,
          maxSpeechDuration: 10,
        ),
      );
      final vad = sherpa.VoiceActivityDetector(
        config: config,
        bufferSizeInSeconds: 30,
      );
      return SileroVadEngine._(vad);
    } on Object {
      return null;
    }
  }

  /// Feeds raw 16 kHz mono PCM16 bytes and returns (normalizedLevel 0..1, completed WAV chunks).
  (double, List<CapturedAudioChunk>) feedPcm16(Uint8List pcmBytes) {
    if (_disposed || pcmBytes.length < 2) return (0, const []);
    final sampleCount = pcmBytes.length ~/ 2;
    final bd = ByteData.sublistView(pcmBytes);
    final floats = Float32List(sampleCount);
    var sumSq = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final s = bd.getInt16(i * 2, Endian.little) / 32768.0;
      floats[i] = s;
      sumSq += s * s;
    }
    final rms = math.sqrt(sumSq / sampleCount);
    final normalizedLevel = (rms * 14.0).clamp(0.0, 1.0);

    _vad.acceptWaveform(floats);
    return (normalizedLevel, _drainSegments());
  }

  /// Flushes any trailing speech when stopping capture.
  List<CapturedAudioChunk> flush() {
    if (_disposed) return const [];
    _vad.flush();
    return _drainSegments();
  }

  List<CapturedAudioChunk> _drainSegments() {
    final out = <CapturedAudioChunk>[];
    while (!_vad.isEmpty()) {
      final seg = _vad.front();
      _vad.pop();
      final samples = seg.samples;
      if (samples.isEmpty) continue;

      final pcm = Uint8List(samples.length * 2);
      final dst = ByteData.sublistView(pcm);
      var peakAbs = 0.0;
      for (var i = 0; i < samples.length; i++) {
        final s = samples[i].clamp(-1.0, 1.0);
        final a = s.abs();
        if (a > peakAbs) peakAbs = a;
        dst.setInt16(i * 2, (s * 32767.0).round().clamp(-32768, 32767), Endian.little);
      }

      if (peakAbs < 0.008) continue;
      final boosted = PcmVadChunker.normalizeSoftSpeech(pcm, peakAbs: peakAbs);
      final startSec = seg.start / 16000.0;
      final endSec = (seg.start + samples.length) / 16000.0;
      out.add(
        CapturedAudioChunk(
          startSec: startSec,
          endSec: endSec,
          wavBytes: PcmVadChunker.encodeWav(boosted),
        ),
      );
    }
    return out;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _vad.free();
  }
}
