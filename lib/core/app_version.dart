/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.1.0';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Transparent, draggable Mini-Caption Overlay for Zoom, Teams, Meet, YouTube & Movies
- Native Windows WASAPI System Audio Loopback (no virtual cables needed)
- 15+ popular languages with Auto-Detect spoken language
- Anti-hallucination engine + continuous same-speaker paragraph merging
- Masked API key protection + in-app Update Checker with What's New''';

  /// Returns true when [remoteTag] (e.g. `v1.2.0`) is strictly newer than [localVersion].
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
