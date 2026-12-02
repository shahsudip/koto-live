import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:koto_live/features/settings/data/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single write path for persisting and retrieving saved [MeetingSession]s.
class SessionsRepository {
  SessionsRepository(this._prefs);

  static const _storageKey = 'koto_live_sessions_v1';
  final SharedPreferences _prefs;

  List<MeetingSession> loadAll() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final sessions =
          decoded
              .whereType<Map<String, dynamic>>()
              .map(MeetingSession.fromJson)
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return List<MeetingSession>.unmodifiable(sessions);
    } on FormatException {
      return const [];
    }
  }

  Future<Result<List<MeetingSession>, StorageFailure>> saveSession(
    MeetingSession session,
  ) async {
    try {
      final current = loadAll().where((s) => s.id != session.id).toList();
      final updated = [session, ...current];
      await _prefs.setString(
        _storageKey,
        jsonEncode(updated.map((s) => s.toJson()).toList(growable: false)),
      );
      return Ok(List<MeetingSession>.unmodifiable(updated));
    } on Exception catch (e) {
      return Err(
        StorageFailure(
          code: 'session_write',
          message: 'Failed to save session: $e',
        ),
      );
    }
  }

  Future<Result<List<MeetingSession>, StorageFailure>> deleteSession(
    String id,
  ) async {
    try {
      final updated = loadAll()
          .where((s) => s.id != id)
          .toList(growable: false);
      await _prefs.setString(
        _storageKey,
        jsonEncode(updated.map((s) => s.toJson()).toList(growable: false)),
      );
      return Ok(List<MeetingSession>.unmodifiable(updated));
    } on Exception catch (e) {
      return Err(
        StorageFailure(
          code: 'session_delete',
          message: 'Failed to delete session: $e',
        ),
      );
    }
  }
}

final sessionsRepositoryProvider = Provider<SessionsRepository>(
  (ref) => SessionsRepository(ref.watch(sharedPreferencesProvider)),
);
