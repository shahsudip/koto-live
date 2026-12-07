/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.8.1';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Broadcast Studio Audio Enhancer (HPF + 200ms RMS Auto-Leveler + Soft Limiter): automatically levels loud close speakers and soft distant voices to the same clear volume and saves enhanced_audio.wav alongside original_audio.wav
- On-Demand "Enhance Audio" in Recordings: re-enhance any saved meeting with Balanced Studio, Max Quiet-Voice Boost (+27.6 dB), or Noisy Room Clarity to regenerate a cleaner multi-speaker script anytime
- Includes v1.8.0 Gemini Live Transcribe WebSocket streaming + live interim captions''';

  /// Returns true when [remoteTag] (e.g. `v1.7.0`) is strictly newer than [localVersion].
  static bool isNewer(String remoteTag, {String localVersion = current}) {
    final remote = _parseParts(remoteTag);
    final local = _parseParts(localVersion);
    for (var i = 0; i < 3; i++) {
      if (remote[i] != local[i]) {
        return remote[i] > local[i];
      }
    }
    return false;
  }

  static List<int> _parseParts(String raw) {
    final cleaned = raw
        .trim()
        .replaceFirst(RegExp('^[vV]'), '')
        .split('+')
        .first
        .split('-')
        .first;
    final segments = cleaned.split('.');
    return List<int>.generate(3, (i) {
      if (i >= segments.length) return 0;
      return int.tryParse(segments[i].trim()) ?? 0;
    });
  }
}
