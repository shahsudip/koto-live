import 'package:flutter/foundation.dart';

/// One immutable speaker turn in a bilingual Japanese -> English conversation.
@immutable
class ConversationTurn {
  const ConversationTurn({
    required this.speaker,
    required this.startSec,
    required this.endSec,
    required this.jpText,
    required this.enText,
  });

  factory ConversationTurn.fromJson(Map<String, dynamic> json) {
    return ConversationTurn(
      speaker: json['speaker'] as String? ?? 'Speaker 1',
      startSec: (json['startSec'] as num? ?? 0).toDouble(),
      endSec: (json['endSec'] as num? ?? 0).toDouble(),
      jpText: json['jpText'] as String? ?? '',
      enText: json['enText'] as String? ?? '',
    );
  }

  final String speaker;
  final double startSec;
  final double endSec;
  final String jpText;
  final String enText;

  Map<String, dynamic> toJson() => {
    'speaker': speaker,
    'startSec': startSec,
    'endSec': endSec,
    'jpText': jpText,
    'enText': enText,
  };

  ConversationTurn copyWith({
    String? speaker,
    double? startSec,
    double? endSec,
    String? jpText,
    String? enText,
  }) {
    return ConversationTurn(
      speaker: speaker ?? this.speaker,
      startSec: startSec ?? this.startSec,
      endSec: endSec ?? this.endSec,
      jpText: jpText ?? this.jpText,
      enText: enText ?? this.enText,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConversationTurn &&
          speaker == other.speaker &&
          startSec == other.startSec &&
          endSec == other.endSec &&
          jpText == other.jpText &&
          enText == other.enText;

  @override
  int get hashCode => Object.hash(speaker, startSec, endSec, jpText, enText);
}

/// Pure helpers for merging consecutive same-speaker turns and formatting exports.
abstract final class TranscriptFormatter {
  /// Joins English fragments cleanly with a single space.
  static String joinEn(String existing, String addition) {
    final left = existing.trim();
    final right = addition.trim();
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    return '$left $right';
  }

  /// Joins Japanese fragments without awkward spaces unless both ends are ASCII alphanumerics.
  static String joinJp(String existing, String addition) {
    final left = existing.trim();
    final right = addition.trim();
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    final asciiEnd = RegExp(r'[A-Za-z0-9]$').hasMatch(left);
    final asciiStart = RegExp('^[A-Za-z0-9]').hasMatch(right);
    return (asciiEnd && asciiStart) ? '$left $right' : '$left$right';
  }

  /// Appends [incoming] turns to [current], merging consecutive turns from the same speaker.
  static List<ConversationTurn> appendMergingSpeaker(
    List<ConversationTurn> current,
    List<ConversationTurn> incoming,
  ) {
    final out = List<ConversationTurn>.of(current);
    for (final turn in incoming) {
      if (out.isNotEmpty && out.last.speaker == turn.speaker) {
        final prev = out.last;
        out[out.length - 1] = prev.copyWith(
          endSec: turn.endSec > prev.endSec ? turn.endSec : prev.endSec,
          enText: joinEn(prev.enText, turn.enText),
          jpText: joinJp(prev.jpText, turn.jpText),
        );
      } else {
        out.add(
          turn.copyWith(
            jpText: turn.jpText.trim(),
            enText: turn.enText.trim(),
          ),
        );
      }
    }
    return List<ConversationTurn>.unmodifiable(out);
  }

  /// Formats seconds as `MM:SS` or `HH:MM:SS`.
  static String formatTimestamp(double seconds) {
    final total = seconds < 0 ? 0 : seconds.floor();
    final hrs = total ~/ 3600;
    final mins = (total % 3600) ~/ 60;
    final secs = total % 60;
    final mm = mins.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Formats seconds as SRT cue timestamp `HH:MM:SS,mmm`.
  static String formatSrtTimestamp(double seconds) {
    final msTotal = seconds < 0 ? 0 : (seconds * 1000).round();
    final hrs = msTotal ~/ 3600000;
    final mins = (msTotal % 3600000) ~/ 60000;
    final secs = (msTotal % 60000) ~/ 1000;
    final ms = msTotal % 1000;
    return '${hrs.toString().padLeft(2, '0')}:'
        '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')},'
        '${ms.toString().padLeft(3, '0')}';
  }

  /// Exports a clean bilingual conversation plain-text script.
  static String toBilingualText(
    String title,
    List<ConversationTurn> turns, {
    String summary = '',
  }) {
    final buf = StringBuffer()
      ..writeln(title)
      ..writeln('=' * 48)
      ..writeln();
    if (summary.trim().isNotEmpty) {
      buf
        ..writeln(summary.trim())
        ..writeln()
        ..writeln('-' * 48)
        ..writeln();
    }
    for (final t in turns) {
      buf.writeln('[${formatTimestamp(t.startSec)}] ${t.speaker}:');
      if (t.jpText.isNotEmpty) buf.writeln('  JP: ${t.jpText}');
      if (t.enText.isNotEmpty) buf.writeln('  EN: ${t.enText}');
      buf.writeln();
    }
    return buf.toString();
  }

  /// Exports Japanese-only conversation text.
  static String toJapaneseText(List<ConversationTurn> turns) {
    return turns
        .where((t) => t.jpText.isNotEmpty || t.enText.isNotEmpty)
        .map(
          (t) =>
              '[${formatTimestamp(t.startSec)}] ${t.speaker}: ${t.jpText.isNotEmpty ? t.jpText : t.enText}',
        )
        .join('\n');
  }

  /// Exports English-only conversation text.
  static String toEnglishText(List<ConversationTurn> turns) {
    return turns
        .where((t) => t.enText.isNotEmpty || t.jpText.isNotEmpty)
        .map(
          (t) =>
              '[${formatTimestamp(t.startSec)}] ${t.speaker}: ${t.enText.isNotEmpty ? t.enText : t.jpText}',
        )
        .join('\n');
  }

  /// Exports SRT subtitles in English (`japanese == false`) or Japanese (`japanese == true`).
  static String toSrt(List<ConversationTurn> turns, {required bool japanese}) {
    final buf = StringBuffer();
    var cue = 1;
    for (final t in turns) {
      final text = japanese ? t.jpText : t.enText;
      if (text.isEmpty) continue;
      final start = formatSrtTimestamp(t.startSec);
      final end = formatSrtTimestamp(
        t.endSec > t.startSec + 0.5 ? t.endSec : t.startSec + 1.0,
      );
      buf
        ..writeln(cue++)
        ..writeln('$start --> $end')
        ..writeln('[${t.speaker}] $text')
        ..writeln();
    }
    return buf.toString();
  }
}
