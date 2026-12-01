import 'dart:typed_data';

import 'package:koto_live/features/sessions/domain/meeting_session.dart';

/// Web stub: browser sessions persist in SharedPreferences and export via clipboard.
Future<String?> saveSessionFilesToDisk({
  required MeetingSession session,
  Uint8List? originalWavBytes,
}) async =>
    null;
