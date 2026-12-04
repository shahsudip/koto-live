/// Single source of truth for Koto Live version metadata and release repo coordinates.
abstract final class AppVersion {
  static const String current = '1.8.0';
  static const String releasesRepo = 'shahsudip/koto-live-releases';
  static const String latestReleaseApi =
      'https://api.github.com/repos/$releasesRepo/releases/latest';
  static const String latestReleasePage =
      'https://github.com/$releasesRepo/releases/latest';

  static const String whatsNewCurrent = '''
- Gemini Live Transcribe (`gemini-3.5-transcribe-live`): real-time word-by-word WebSocket streaming captions + fast ~300ms text translation for AI Studio (`AIza...`) keys, with automatic REST 2-Step fallback for Vertex AI Express (`AQ...`) keys
- Live Italic Interim Caption Strip: shows mid-sentence speech live above the controls without rebuilding the transcript list
- Hybrid VAD (`audioStreamEnd`): cleanly finalizes sentences on pause and stop
- Includes all v1.7.1 multi-speaker diarization, non-blocking WeSpeaker load, WASAPI auto-reconnect, and compact native Settings improvements''';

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
