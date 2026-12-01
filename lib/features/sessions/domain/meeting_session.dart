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
    this.isEnhanced = false,
    this.savedFolderPath,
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
      isEnhanced: json['isEnhanced'] as bool? ?? false,
      savedFolderPath: json['savedFolderPath'] as String?,
    );
  }

  final String id;
  final String title;
  final DateTime createdAt;
  final List<ConversationTurn> turns;
  final String summary;
  final bool isEnhanced;
  final String? savedFolderPath;

  int get speakerCount => turns.map((t) => t.speaker).toSet().length;

  MeetingSession copyWith({
    String? title,
    List<ConversationTurn>? turns,
    String? summary,
    bool? isEnhanced,
    String? savedFolderPath,
  }) {
    return MeetingSession(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      turns: turns ?? this.turns,
      summary: summary ?? this.summary,
      isEnhanced: isEnhanced ?? this.isEnhanced,
      savedFolderPath: savedFolderPath ?? this.savedFolderPath,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'turns': turns.map((t) => t.toJson()).toList(growable: false),
        'summary': summary,
        'isEnhanced': isEnhanced,
        'savedFolderPath': savedFolderPath,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeetingSession &&
          id == other.id &&
          title == other.title &&
          createdAt == other.createdAt &&
          summary == other.summary &&
          isEnhanced == other.isEnhanced &&
          savedFolderPath == other.savedFolderPath &&
          listEquals(turns, other.turns);

  @override
  int get hashCode => Object.hash(
        id,
        title,
        createdAt,
        summary,
        isEnhanced,
        savedFolderPath,
        Object.hashAll(turns),
      );
}
