/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.7.1';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Fixed multi-speaker diarization: tightened WeSpeaker voiceprint threshold (0.66), added 2-half multi-speaker split detection, and removed Speaker 1 prompt bias
- Instant Start Listening: WeSpeaker model now downloads/loads asynchronously in the background without ever blocking recording startup
- Smooth low-CPU rendering: isolated live audioLevel updates to the waveform/VU bar so transcripts never rebuild on audio ticks
- Windows WASAPI auto-reconnects if headphones/speakers switch mid-session, Mini-Overlay restores cleanly to 840x580, and Windows now includes the compact native Settings screen
- Android: recording only requires Microphone permission (declining Storage no longer blocks recording)''';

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
