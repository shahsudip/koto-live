import 'package:flutter/foundation.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';

/// Immutable saved transcript session.
@immutable
class MeetingSession {
  const MeetingSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.turns,
    required this.summary,
  });

  factory MeetingSession.fromJson(Map<String, dynamic> json) {
    final rawTurns = json['turns'] as List<dynamic>? ?? const [];
    return MeetingSession(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Untitled Session',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      turns: rawTurns
          .whereType<Map<String, dynamic>>()
          .map(ConversationTurn.fromJson)
          .toList(growable: false),
      summary: json['summary'] as String? ?? '',
    );
  }

  final String id;
  final String title;
  final DateTime createdAt;
  final List<ConversationTurn> turns;
  final String summary;

  int get speakerCount => turns.map((t) => t.speaker).toSet().length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'turns': turns.map((t) => t.toJson()).toList(growable: false),
        'summary': summary,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeetingSession &&
          id == other.id &&
          title == other.title &&
          createdAt == other.createdAt &&
          summary == other.summary &&
          listEquals(turns, other.turns);

  @override
  int get hashCode => Object.hash(id, title, createdAt, summary, Object.hashAll(turns));
}
