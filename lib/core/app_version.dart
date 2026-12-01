/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.3.0';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Neural Silero VAD (ONNX, 0.6 MB local CPU) filters out drama BGM, keyboard clicks, and room noise while catching soft human speech
- Faster, more reliable live audio API (thinkingLevel: LOW, 45s timeout, auto-retry, dialogue-over-BGM prompt)
- Soft & distant voice 12x (+21.5 dB) speech gain boost + 0.4s continuous speech overlap
- Transparent, draggable Mini-Caption Overlay + 15+ languages + 1-click Auto-Updater''';

  /// Returns true when [remoteTag] (e.g. `v1.4.0`) is strictly newer than [localVersion].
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
