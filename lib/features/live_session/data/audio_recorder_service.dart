import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/features/live_session/data/silero_vad_engine_web.dart'
    if (dart.library.io) 'package:koto_live/features/live_session/data/silero_vad_engine_io.dart';
import 'package:record/record.dart';

/// Special device ID representing native Windows WASAPI System Audio Loopback.
const systemLoopbackDeviceId = '__wasapi_loopback__';

/// A segmented speech utterance ready for translation.
class CapturedAudioChunk {
  const CapturedAudioChunk({
    required this.startSec,
    required this.endSec,
    required this.wavBytes,
    this.detectedSpeaker,
  });

  final double startSec;
  final double endSec;
  final Uint8List wavBytes;

  /// Optional speaker label identified locally via WeSpeaker voiceprint (`Speaker 1`, `Speaker 2`, ...).
  final String? detectedSpeaker;
}

/// Selectable input audio device metadata.
class AudioInputOption {
  const AudioInputOption({required this.id, required this.label});

  final String id;
  final String label;
}

/// Injectable audio capture seam (faked in tests).
abstract interface class AudioCaptureService {
  Stream<CapturedAudioChunk> get chunks;
  Stream<double> get levels;

  /// Continuous 16 kHz mono PCM16 audio frames for real-time WebSocket streaming.
  Stream<Uint8List> get rawPcmStream;

  Future<List<AudioInputOption>> listInputDevices();

  Future<Result<void, AudioCaptureFailure>> start({String? deviceId});
  Future<void> setPaused({required bool paused});
  Future<void> stop();

  /// Returns and clears the uncut 16 kHz mono PCM16 audio recorded during the session.
  Uint8List? takeRecordedPcm();

  Future<void> dispose();
}

/// Pure Dart 16 kHz PCM16 adaptive-floor VAD chunker with automatic soft-voice gain boost.
class PcmVadChunker {
  PcmVadChunker({
    this.sampleRate = 16000,
    this.silenceSec = 0.85,
    this.maxChunkSec = 10.0,
    this.minSpeechSec = 0.40,
    this.rmsThreshold = 0.005,
    this.minPeakThreshold = 0.012,
  });

  final int sampleRate;
  final double silenceSec;
  final double maxChunkSec;
  final double minSpeechSec;
  final double rmsThreshold;
  final double minPeakThreshold;

  final List<int> _activeBytes = [];
  final List<int> _preRollBytes = [];
  bool _inSpeech = false;
  double _speechStartSec = 0;
  int _silenceSamples = 0;
  int _voicedSamples = 0;
  double _peakAbs = 0;
  double _noiseFloor = 0.002;

  int get _preRollMaxBytes => (sampleRate * 0.30).round() * 2;

  /// Returns (rmsNormalized 0..1, optional completed WAV chunk).
  (double, CapturedAudioChunk?) feedPcm16(Uint8List pcmBytes, double nowSec) {
    final sampleCount = pcmBytes.length ~/ 2;
    if (sampleCount == 0) return (0, null);

    final bd = ByteData.sublistView(pcmBytes);
    var sumSq = 0.0;
    var localPeak = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final s = bd.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += s * s;
      final a = s.abs();
      if (a > localPeak) localPeak = a;
    }
    final rms = math.sqrt(sumSq / sampleCount);
    final normalizedLevel = (rms * 14.0).clamp(0.0, 1.0);
    final adaptiveThreshold = math.max(rmsThreshold, _noiseFloor * 2.2);
    final isVoiced =
        rms >= adaptiveThreshold || localPeak >= (minPeakThreshold * 1.4);
    final durationSec = sampleCount / sampleRate;

    if (!_inSpeech) {
      if (isVoiced) {
        _inSpeech = true;
        final preSec = (_preRollBytes.length / 2) / sampleRate;
        _speechStartSec = math.max(0, nowSec - durationSec - preSec);
        _activeBytes
          ..clear()
          ..addAll(_preRollBytes)
          ..addAll(pcmBytes);
        _preRollBytes.clear();
        _silenceSamples = 0;
        _voicedSamples = sampleCount;
        _peakAbs = localPeak;
      } else {
        // Slowly adapt ambient noise floor during quiet frames
        _noiseFloor = (_noiseFloor * 0.92) + (rms * 0.08);
        _preRollBytes.addAll(pcmBytes);
        if (_preRollBytes.length > _preRollMaxBytes) {
          _preRollBytes.removeRange(0, _preRollBytes.length - _preRollMaxBytes);
        }
      }
      return (normalizedLevel, null);
    }

    _activeBytes.addAll(pcmBytes);
    if (localPeak > _peakAbs) _peakAbs = localPeak;
    if (isVoiced) {
      _silenceSamples = 0;
      _voicedSamples += sampleCount;
    } else {
      _silenceSamples += sampleCount;
    }

    final activeSec = (_activeBytes.length / 2) / sampleRate;
    final curSilenceSec = _silenceSamples / sampleRate;
    if (curSilenceSec >= silenceSec || activeSec >= maxChunkSec) {
      return (normalizedLevel, _emit(nowSec));
    }
    return (normalizedLevel, null);
  }

  CapturedAudioChunk? flush(double nowSec) {
    if (!_inSpeech) return null;
    return _emit(nowSec);
  }

  CapturedAudioChunk? _emit(double endSec) {
    final pcm = Uint8List.fromList(_activeBytes);
    final start = _speechStartSec;
    final voicedSec = _voicedSamples / sampleRate;
    final peak = _peakAbs;
    _activeBytes.clear();
    _silenceSamples = 0;
    _voicedSamples = 0;
    _peakAbs = 0;
    _inSpeech = false;

    final durationSec = (pcm.length / 2) / sampleRate;
    if (durationSec < minSpeechSec ||
        voicedSec < 0.25 ||
        peak < minPeakThreshold) {
      return null;
    }

    final boosted = normalizeSoftSpeech(pcm, peakAbs: peak);
    return CapturedAudioChunk(
      startSec: start,
      endSec: endSec,
      wavBytes: encodeWav(boosted, sampleRate: sampleRate),
    );
  }

  /// Applies bounded automatic gain (up to 12x / +21.5 dB) so quiet/distant voices
  /// arrive at studio loudness (peak ~ 0.85) for accurate transcription.
  static Uint8List normalizeSoftSpeech(
    Uint8List pcm16Mono, {
    required double peakAbs,
    double targetPeak = 0.85,
    double maxGain = 12.0,
  }) {
    if (peakAbs <= 1e-6 || peakAbs >= targetPeak) return pcm16Mono;
    final gain = math.min(maxGain, targetPeak / peakAbs);
    if (gain <= 1.05) return pcm16Mono;

    final sampleCount = pcm16Mono.length ~/ 2;
    final src = ByteData.sublistView(pcm16Mono);
    final out = Uint8List(pcm16Mono.length);
    final dst = ByteData.sublistView(out);
    for (var i = 0; i < sampleCount; i++) {
      final s = (src.getInt16(i * 2, Endian.little) * gain).round().clamp(
        -32768,
        32767,
      );
      dst.setInt16(i * 2, s, Endian.little);
    }
    return out;
  }

  /// Wraps raw 16-bit mono little-endian PCM bytes with a standard 44-byte RIFF WAV header.
  static Uint8List encodeWav(Uint8List pcm16Mono, {int sampleRate = 16000}) {
    final dataLen = pcm16Mono.length;
    final header = ByteData(44)
      ..setUint32(0, 0x52494646) // 'RIFF'
      ..setUint32(4, 36 + dataLen, Endian.little)
      ..setUint32(8, 0x57415645) // 'WAVE'
      ..setUint32(12, 0x666D7420) // 'fmt '
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little) // PCM
      ..setUint16(22, 1, Endian.little) // Mono
      ..setUint32(24, sampleRate, Endian.little)
      ..setUint32(28, sampleRate * 2, Endian.little) // Byte rate
      ..setUint16(32, 2, Endian.little) // Block align
      ..setUint16(34, 16, Endian.little) // Bits per sample
      ..setUint32(36, 0x64617461) // 'data'
      ..setUint32(40, dataLen, Endian.little);

    final out = Uint8List(44 + dataLen)
      ..setRange(0, 44, header.buffer.asUint8List())
      ..setRange(44, 44 + dataLen, pcm16Mono);
    return out;
  }
}

/// Cross-platform audio recorder:
/// - Windows: native WASAPI System Audio Loopback (Zoom/Teams/Meet/YouTube/Movies) + Microphones.
/// - Web & Android: `package:record` PCM16 stream.
class RecordAudioCaptureService implements AudioCaptureService {
  static const _loopbackCtrl = MethodChannel(
    'dev.sudip.koto_live/loopback_ctrl',
  );
  static const _loopbackStream = EventChannel(
    'dev.sudip.koto_live/loopback_stream',
  );

  final AudioRecorder _recorder = AudioRecorder();
  final StreamController<CapturedAudioChunk> _chunkCtrl =
      StreamController<CapturedAudioChunk>.broadcast();
  final StreamController<double> _levelCtrl =
      StreamController<double>.broadcast();
  final StreamController<Uint8List> _rawPcmCtrl =
      StreamController<Uint8List>.broadcast();

  StreamSubscription<Uint8List>? _pcmSub;
  StreamSubscription<dynamic>? _loopbackSub;
  PcmVadChunker _vad = PcmVadChunker();
  SileroVadEngine? _sileroVad;
  final BytesBuilder _fullPcmBuffer = BytesBuilder(copy: false);
  static const int _maxFullPcmBytes = 16000 * 2 * 60 * 30; // 30 min cap
  Stopwatch? _stopwatch;
  bool _paused = false;
  bool _usingLoopback = false;

  bool get _supportsWindowsLoopback =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  Stream<CapturedAudioChunk> get chunks => _chunkCtrl.stream;

  @override
  Stream<double> get levels => _levelCtrl.stream;

  @override
  Stream<Uint8List> get rawPcmStream => _rawPcmCtrl.stream;

  @override
  Future<List<AudioInputOption>> listInputDevices() async {
    final options = <AudioInputOption>[];
    if (_supportsWindowsLoopback) {
      options.add(
        const AudioInputOption(
          id: systemLoopbackDeviceId,
          label: 'System Audio (Zoom / Teams / Meet / YouTube / Movies)',
        ),
      );
    }
    try {
      final devices = await _recorder.listInputDevices();
      options.addAll(
        devices.map(
          (d) => AudioInputOption(id: d.id, label: 'Mic: ${d.label}'),
        ),
      );
    } on Exception {
      // Ignore mic enumeration failures when only loopback is available.
    }
    return List<AudioInputOption>.unmodifiable(options);
  }

  void _handlePcmBytes(Uint8List pcmBytes) {
    if (_paused) {
      _levelCtrl.add(0);
      return;
    }
    if (_fullPcmBuffer.length + pcmBytes.length <= _maxFullPcmBytes) {
      _fullPcmBuffer.add(pcmBytes);
    }
    if (_rawPcmCtrl.hasListener) {
      _rawPcmCtrl.add(pcmBytes);
    }
    final silero = _sileroVad;
    if (silero != null) {
      final (level, chunks) = silero.feedPcm16(pcmBytes);
      _levelCtrl.add(level);
      chunks.forEach(_chunkCtrl.add);
      return;
    }
    final nowSec = (_stopwatch?.elapsedMilliseconds ?? 0) / 1000.0;
    final (level, chunk) = _vad.feedPcm16(pcmBytes, nowSec);
    _levelCtrl.add(level);
    if (chunk != null) {
      _chunkCtrl.add(chunk);
    }
  }

  @override
  Future<Result<void, AudioCaptureFailure>> start({String? deviceId}) async {
    final wantLoopback =
        _supportsWindowsLoopback &&
        (deviceId == null ||
            deviceId.isEmpty ||
            deviceId == systemLoopbackDeviceId);

    _sileroVad?.dispose();
    _sileroVad = await SileroVadEngine.tryCreate();
    _fullPcmBuffer.clear();

    if (wantLoopback) {
      try {
        _vad = PcmVadChunker(rmsThreshold: 0.0035, minPeakThreshold: 0.010);
        _paused = false;
        _usingLoopback = true;
        _stopwatch = Stopwatch()..start();

        _loopbackSub = _loopbackStream.receiveBroadcastStream().listen(
          (dynamic event) {
            if (event is Uint8List) {
              _handlePcmBytes(event);
            }
          },
          onError: (Object _) {
            _levelCtrl.add(0);
          },
        );
        await _loopbackCtrl.invokeMethod<bool>('start');
        return const Ok(null);
      } on Exception catch (e) {
        await stop();
        return Err(
          AudioCaptureFailure(
            code: 'loopback_failed',
            message: 'Could not start Windows System Audio capture: $e',
          ),
        );
      }
    }

    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        return const Err(
          AudioCaptureFailure(
            code: 'permission_denied',
            message:
                'Microphone permission was denied. Allow audio access and try again.',
          ),
        );
      }

      InputDevice? selectedDevice;
      if (deviceId != null && deviceId.isNotEmpty) {
        final devices = await _recorder.listInputDevices();
        for (final d in devices) {
          if (d.id == deviceId) {
            selectedDevice = d;
            break;
          }
        }
      }

      _vad = PcmVadChunker();
      _paused = false;
      _usingLoopback = false;
      _stopwatch = Stopwatch()..start();

      final stream = await _recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          device: selectedDevice,
        ),
      );

      _pcmSub = stream.listen(
        _handlePcmBytes,
        onError: (Object _) {
          _levelCtrl.add(0);
        },
      );
      return const Ok(null);
    } on Exception catch (e) {
      return Err(
        AudioCaptureFailure(
          code: 'start_failed',
          message: 'Could not start audio capture: $e',
        ),
      );
    }
  }

  @override
  Future<void> setPaused({required bool paused}) async {
    _paused = paused;
    if (paused) _levelCtrl.add(0);
  }

  @override
  Future<void> stop() async {
    if (_usingLoopback) {
      _usingLoopback = false;
      try {
        await _loopbackCtrl.invokeMethod<bool>('stop');
      } on Exception {
        // Ignore platform stop errors on teardown.
      }
      await _loopbackSub?.cancel();
      _loopbackSub = null;
    }
    await _pcmSub?.cancel();
    _pcmSub = null;
    final silero = _sileroVad;
    if (silero != null) {
      silero.flush().forEach(_chunkCtrl.add);
      silero.dispose();
      _sileroVad = null;
    } else {
      final nowSec = (_stopwatch?.elapsedMilliseconds ?? 0) / 1000.0;
      final tail = _vad.flush(nowSec);
      if (tail != null) _chunkCtrl.add(tail);
    }
    _stopwatch?.stop();
    _stopwatch = null;
    _levelCtrl.add(0);
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
  }

  @override
  Uint8List? takeRecordedPcm() {
    if (_fullPcmBuffer.isEmpty) return null;
    return _fullPcmBuffer.takeBytes();
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
    await _chunkCtrl.close();
    await _levelCtrl.close();
    await _rawPcmCtrl.close();
  }
}

final audioCaptureServiceProvider = Provider<AudioCaptureService>((ref) {
  final service = RecordAudioCaptureService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
