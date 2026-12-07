import 'dart:io';
import 'dart:typed_data';

import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:path_provider/path_provider.dart';

/// Persists original WAV, enhanced WAV, and JP/EN/SRT transcript files to Documents/KotoLive.
Future<String?> saveSessionFilesToDisk({
  required MeetingSession session,
  Uint8List? originalWavBytes,
  Uint8List? enhancedWavBytes,
}) async {
  try {
    final docs = await getApplicationDocumentsDirectory();
    final sep = Platform.pathSeparator;
    final dir = Directory(
      '${docs.path}${sep}KotoLive${sep}Sessions$sep${session.id}',
    );
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }

    if (originalWavBytes != null && originalWavBytes.length > 44) {
      await File(
        '${dir.path}${sep}original_audio.wav',
      ).writeAsBytes(originalWavBytes, flush: true);
    }

    if (enhancedWavBytes != null && enhancedWavBytes.length > 44) {
      await File(
        '${dir.path}${sep}enhanced_audio.wav',
      ).writeAsBytes(enhancedWavBytes, flush: true);
    }

    await File('${dir.path}${sep}transcript_bilingual.txt').writeAsString(
      TranscriptFormatter.toBilingualText(
        session.title,
        session.turns,
        summary: session.summary,
      ),
    );
    await File('${dir.path}${sep}transcript_jp.txt').writeAsString(
      TranscriptFormatter.toJapaneseText(session.turns),
    );
    await File('${dir.path}${sep}transcript_en.txt').writeAsString(
      TranscriptFormatter.toEnglishText(session.turns),
    );
    await File('${dir.path}${sep}subtitles_en.srt').writeAsString(
      TranscriptFormatter.toSrt(session.turns, japanese: false),
    );
    return dir.path;
  } on Object {
    return null;
  }
}

/// Loads raw 16 kHz mono PCM16 bytes from a saved session's `original_audio.wav`.
Future<Uint8List?> loadOriginalPcmFromDisk(String? folderPath) async {
  if (folderPath == null || folderPath.trim().isEmpty) return null;
  try {
    final sep = Platform.pathSeparator;
    final wavFile = File('$folderPath${sep}original_audio.wav');
    if (!wavFile.existsSync()) return null;
    final bytes = await wavFile.readAsBytes();
    if (bytes.length <= 44) return null;
    return Uint8List.sublistView(bytes, 44);
  } on Object {
    return null;
  }
}
