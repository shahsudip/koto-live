import 'dart:typed_data';

import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';

/// Web stub: Web builds fall back cleanly to adaptive [PcmVadChunker].
class SileroVadEngine {
  static Future<SileroVadEngine?> tryCreate() async => null;

  (double, List<CapturedAudioChunk>) feedPcm16(Uint8List pcmBytes) =>
      (0, const []);

  List<CapturedAudioChunk> flush() => const [];

  void dispose() {}
}
