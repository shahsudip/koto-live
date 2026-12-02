import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/features/sessions/data/sessions_repository.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';

/// Single ViewModel owning the saved session archive list.
class SessionsNotifier extends Notifier<List<MeetingSession>> {
  @override
  List<MeetingSession> build() {
    return ref.watch(sessionsRepositoryProvider).loadAll();
  }

  Future<Result<void, StorageFailure>> saveSession(
    MeetingSession session,
  ) async {
    final res = await ref.read(sessionsRepositoryProvider).saveSession(session);
    if (!ref.mounted) return const Ok(null);
    switch (res) {
      case Ok(:final value):
        state = value;
        return const Ok(null);
      case Err(:final failure):
        return Err(failure);
    }
  }

  Future<Result<void, StorageFailure>> renameSession(
    String id,
    String newTitle,
  ) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return const Ok(null);
    final matchIndex = state.indexWhere((s) => s.id == id);
    if (matchIndex < 0) return const Ok(null);
    final updated = state[matchIndex].copyWith(title: trimmed);
    return saveSession(updated);
  }

  Future<Result<void, StorageFailure>> deleteSession(String id) async {
    final res = await ref.read(sessionsRepositoryProvider).deleteSession(id);
    if (!ref.mounted) return const Ok(null);
    switch (res) {
      case Ok(:final value):
        state = value;
        return const Ok(null);
      case Err(:final failure):
        return Err(failure);
    }
  }
}

final sessionsProvider =
    NotifierProvider<SessionsNotifier, List<MeetingSession>>(
      SessionsNotifier.new,
    );
