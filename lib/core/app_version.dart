/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.6.0';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Native Desktop Utility UI: removed webpage sidebar, compact 840x580 default window, 52px native toolbar, slide-over Archive panel, and native Settings dialog
- Pixel-Recorder Mobile UI: full-bleed live transcript canvas with tactile 66px circular Record dock and native bottom sheets for Archive & Settings
- Segmented hardware-style VU audio meter + Local WeSpeaker Voiceprints (Speaker 1..10+)
- Audio-Grounded 2-Step High-Accuracy Engine (gemini-3.5-transcribe) + Local Silero VAD + Mini Floating Overlay''';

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
    final cleaned = raw.trim().replaceFirst(RegExp('^[vV]'), '').split('+').first.split('-').first;
    final segments = cleaned.split('.');
    return List<int>.generate(3, (i) {
      if (i >= segments.length) return 0;
      return int.tryParse(segments[i].trim()) ?? 0;
    });
  }
}
