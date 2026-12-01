/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.5.0';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Local Neural WeSpeaker Voiceprints (sherpa_onnx): remembers Speaker 1..10+ mathematically by voice across scenes & meetings even when characters leave and return
- Audio-Grounded 2-Step High-Accuracy Engine: gemini-3.5-transcribe verbatim hearing + audio-aware translation & speaker splitting
- Whisper-inspired hallucination guard + full original .wav recording & Background Studio Enhancement
- Local Silero VAD (ONNX) + Transparent Draggable Mini-Caption Overlay + 15+ languages + Session Search''';

  /// Returns true when [remoteTag] (e.g. `v1.6.0`) is strictly newer than [localVersion].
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
    final cleaned = raw.trim().replaceFirst(RegExp('^[vV]'), '').split('+').first.split('-').first;
    final segments = cleaned.split('.');
    return List<int>.generate(3, (i) {
      if (i >= segments.length) return 0;
      return int.tryParse(segments[i].trim()) ?? 0;
    });
  }
}
