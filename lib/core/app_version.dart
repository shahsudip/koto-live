/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.7.0';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Native Mobile App UI: 3-tab Material 3 NavigationBar (Studio, Recordings, Settings), real-time scrolling audio waveform visualizer, tactile Record dock with haptics
- Runtime Android Permissions: first-launch & pre-record Microphone and Storage permission sheet + live App Permissions card in Settings
- Native Desktop Utility UI: compact 840x580 window, 52px toolbar, slide-over Archive drawer, native Settings dialog
- Audio-Grounded 2-Step High-Accuracy Engine (gemini-3.5-transcribe) + Local Silero VAD + WeSpeaker Voiceprints''';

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
