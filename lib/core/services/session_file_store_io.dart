import 'dart:io';
import 'dart:typed_data';

import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:path_provider/path_provider.dart';

/// Persists original WAV audio + JP/EN/SRT transcript files to local Documents/KotoLive.
Future<String?> saveSessionFilesToDisk({
  required MeetingSession session,
  Uint8List? originalWavBytes,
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
