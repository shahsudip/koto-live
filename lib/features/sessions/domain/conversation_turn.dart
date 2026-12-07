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

/// Pure helpers for merging consecutive same-speaker turns, NLP discourse line-breaking,
/// and formatting exports.
abstract final class TranscriptFormatter {
  static final RegExp _enSectionStart = RegExp(
    r'^(?:Question|Problem|Part|Section|Step|Option|Choice|Example)\s+[0-9A-Za-z]+|^[1-9][\.\)]\s|^[A-D]\)\s',
    caseSensitive: false,
  );

  static final RegExp _jpSectionStart = RegExp(
    r'^(?:\u554f\u984c|\u7b2c[0-9\uff10-\uff19]+\u554f|\u30dd\u30a4\u30f3\u30c8|\u30b9\u30c6\u30c3\u30d7|\u4f8b\u984c|[1-9\uff11-\uff19]\u756a|[\u2460-\u2468]|\uff08[1-9\uff11-\uff19]\uff09|\([1-9]\))',
  );

  static final RegExp _enInlineBreak = RegExp(
    r'(?<=\S)\s+(?=(?:Question|Problem|Part|Section|Step|Option|Choice)\s+[0-9]+)|(?<=[.?!:;])\s+(?=[1-9][\.\)]\s|[A-D]\)\s)',
    caseSensitive: false,
  );

  static final RegExp _jpInlineBreak = RegExp(
    r'(?<=[^\s\n])\s*(?=(?:\u554f\u984c\s*[0-9\uff10-\uff19]+|\u7b2c[0-9\uff10-\uff19]+\u554f|[1-9\uff11-\uff19]\u756a|[\u2460-\u2468]|\uff08[1-9\uff11-\uff19]\uff09))',
  );

  /// Inserts clean line breaks before mid-passage question headers and numbered options.
  static String formatStructuredEn(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    return trimmed
        .replaceAll(_enInlineBreak, '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }

  /// Inserts clean line breaks before mid-passage Japanese headers (`問題1`, `1番`, `①`, etc.).
  static String formatStructuredJp(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    return trimmed
        .replaceAll(_jpInlineBreak, '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }

  /// Joins English fragments cleanly, breaking to a new line on structural markers or pauses.
  static String joinEn(
    String existing,
    String addition, {
    bool forceNewLine = false,
  }) {
    final left = formatStructuredEn(existing);
    final right = formatStructuredEn(addition);
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    if (forceNewLine || _enSectionStart.hasMatch(right)) {
      return '$left\n$right';
    }
    return '$left $right';
  }

  /// Joins Japanese fragments without awkward spaces, breaking to a new line on headers/options or pauses.
  static String joinJp(
    String existing,
    String addition, {
    bool forceNewLine = false,
  }) {
    final left = formatStructuredJp(existing);
    final right = formatStructuredJp(addition);
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    if (forceNewLine || _jpSectionStart.hasMatch(right)) {
      return '$left\n$right';
    }
    final asciiEnd = RegExp(r'[A-Za-z0-9]$').hasMatch(left);
    final asciiStart = RegExp('^[A-Za-z0-9]').hasMatch(right);
    return (asciiEnd && asciiStart) ? '$left $right' : '$left$right';
  }

  /// Appends [incoming] turns to [current], merging consecutive turns from the same speaker
  /// while preserving line breaks across long pauses (>= 2.2s) and numbered tutorial/JLPT options.
  static List<ConversationTurn> appendMergingSpeaker(
    List<ConversationTurn> current,
    List<ConversationTurn> incoming,
  ) {
    final out = List<ConversationTurn>.of(current);
    for (final turn in incoming) {
      if (out.isNotEmpty && out.last.speaker == turn.speaker) {
        final prev = out.last;
        final pauseGapSec = turn.startSec - prev.endSec;
        final pauseBreak = pauseGapSec >= 2.2;
        out[out.length - 1] = prev.copyWith(
          endSec: turn.endSec > prev.endSec ? turn.endSec : prev.endSec,
          enText: joinEn(prev.enText, turn.enText, forceNewLine: pauseBreak),
          jpText: joinJp(prev.jpText, turn.jpText, forceNewLine: pauseBreak),
        );
      } else {
        out.add(
          turn.copyWith(
            enText: formatStructuredEn(turn.enText),
            jpText: formatStructuredJp(turn.jpText),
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
