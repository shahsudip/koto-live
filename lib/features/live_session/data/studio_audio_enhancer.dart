import 'dart:math' as math;
import 'dart:typed_data';

/// Acoustic enhancement presets for post-recording meeting leveling & clarity.
enum AudioEnhanceProfile {
  /// Balanced broadcast leveling (up to +23 dB boost for quiet voices).
  balanced(
    label: 'Balanced Studio',
    description:
        'Evens out loud and quiet speakers while keeping room tone natural.',
    targetRms: 0.16,
    maxGain: 14,
    noiseGateRms: 0.004,
    highPassHz: 85,
  ),

  /// Aggressive boost for distant or very soft speakers (up to +27.6 dB).
  maxQuietVoice(
    label: 'Max Quiet-Voice Boost',
    description:
        'Strongest lift for soft or far-away voices across a conference table.',
    targetRms: 0.20,
    maxGain: 24,
    noiseGateRms: 0.0025,
    highPassHz: 90,
  ),

  /// Stronger rumble cut & higher gate for noisy rooms, AC hum, or projector fans.
  noisyRoom(
    label: 'Noisy Room Clarity',
    description:
        'Suppresses background AC/fan noise while keeping speech clear.',
    targetRms: 0.15,
    maxGain: 10,
    noiseGateRms: 0.009,
    highPassHz: 115,
  );

  const AudioEnhanceProfile({
    required this.label,
    required this.description,
    required this.targetRms,
    required this.maxGain,
    required this.noiseGateRms,
    required this.highPassHz,
  });

  final String label;
  final String description;
  final double targetRms;
  final double maxGain;
  final double noiseGateRms;
  final double highPassHz;
}

/// Pure-Dart broadcast audio leveler for 16 kHz mono PCM16 recordings.
///
/// Pipeline:
/// 1. 1st-order IIR High-Pass Filter (removes DC offset, AC hum, table bumps).
/// 2. Frame-based RMS Automatic Gain Control (AGC) with smooth attack/release
///    envelope so quiet distant speakers are boosted while loud speakers are
///    tamed within the same recording.
/// 3. Soft-knee tanh limiter so sudden loud bursts never digitally clip.
abstract final class StudioAudioEnhancer {
  static const int _sampleRate = 16000;

  /// Enhances raw 16 kHz mono little-endian PCM16 bytes and returns leveled PCM16 bytes.
  static Uint8List enhancePcm16(
    Uint8List pcm16, {
    AudioEnhanceProfile profile = AudioEnhanceProfile.balanced,
  }) {
    final sampleCount = pcm16.length ~/ 2;
    if (sampleCount == 0) return Uint8List(0);

    final src = ByteData.sublistView(pcm16);
    final floats = Float64List(sampleCount);

    // Stage 1: High-pass filter (y[n] = alpha * (y[n-1] + x[n] - x[n-1]))
    final rc = 1.0 / (2.0 * math.pi * profile.highPassHz);
    const dt = 1.0 / _sampleRate;
    final alpha = rc / (rc + dt);
    var prevX = 0.0;
    var prevY = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final x = src.getInt16(i * 2, Endian.little) / 32768.0;
      final y = alpha * (prevY + x - prevX);
      prevX = x;
      prevY = y;
      floats[i] = y;
    }

    // Stage 2: Frame-based target gain estimation (200 ms windows)
    const frameSize = 3200; // 200 ms @ 16 kHz
    final frameCount = (sampleCount + frameSize - 1) ~/ frameSize;
    final frameGains = Float64List(frameCount);

    for (var f = 0; f < frameCount; f++) {
      final start = f * frameSize;
      final end = math.min(start + frameSize, sampleCount);
      var sumSq = 0.0;
      for (var i = start; i < end; i++) {
        final s = floats[i];
        sumSq += s * s;
      }
      final rms = math.sqrt(sumSq / math.max(1, end - start));
      if (rms < profile.noiseGateRms) {
        // Keep room silence quiet instead of amplifying hiss.
        frameGains[f] = 0.5;
      } else {
        final desired = profile.targetRms / rms;
        frameGains[f] = desired.clamp(0.35, profile.maxGain);
      }
    }

    // Stage 3: Smooth per-sample gain envelope (fast attack, gentle release) + soft limiter
    final attackCoeff = math.exp(-1.0 / (0.035 * _sampleRate));
    final releaseCoeff = math.exp(-1.0 / (0.220 * _sampleRate));
    var currentGain = frameGains[0];

    final out = Uint8List(sampleCount * 2);
    final dst = ByteData.sublistView(out);

    for (var i = 0; i < sampleCount; i++) {
      final targetGain = frameGains[i ~/ frameSize];
      final coeff = targetGain < currentGain ? attackCoeff : releaseCoeff;
      currentGain = coeff * currentGain + (1.0 - coeff) * targetGain;

      final leveled = floats[i] * currentGain;
      final limited = _softLimit(leveled);
      final pcmVal = (limited * 32767.0).round().clamp(-32768, 32767);
      dst.setInt16(i * 2, pcmVal, Endian.little);
    }

    return out;
  }

  /// Soft-knee saturation above 0.85 so loud peaks compress smoothly without hard clipping.
  static double _softLimit(double x) {
    const knee = 0.85;
    final absX = x.abs();
    if (absX <= knee) return x;
    final excess = (absX - knee) / (1.0 - knee);
    // Smooth asymptotic curve approaching 0.99
    final compressed = knee + (1.0 - knee) * (1.0 - math.exp(-excess)) * 0.94;
    return x.isNegative ? -compressed : compressed;
  }
}
