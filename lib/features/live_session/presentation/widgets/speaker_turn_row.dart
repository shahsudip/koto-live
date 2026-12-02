import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:koto_live/core/layout/window_size_class.dart';
import 'package:koto_live/core/services/text_export_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';

/// Adaptive editorial script row for one continuous speaker turn.
///
/// Uses a stacked full-width reading layout on compact phones (`< 600px`) and a
/// classic two-column margin-note stationery layout on medium/wide viewports.
class SpeakerTurnRow extends StatelessWidget {
  const SpeakerTurnRow({
    required this.turn,
    required this.showJapanese,
    this.hapticsEnabled = true,
    super.key,
  });

  final ConversationTurn turn;
  final bool showJapanese;
  final bool hapticsEnabled;

  Future<void> _copyTurn(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final haptics = context.washiHaptics;
    haptics.fire(haptics.select, enabled: hapticsEnabled);

    final buffer = StringBuffer('[${turn.speaker}] ');
    if (turn.enText.isNotEmpty) {
      buffer.write(turn.enText);
      if (showJapanese &&
          turn.jpText.isNotEmpty &&
          turn.jpText != turn.enText) {
        buffer.write('\n${turn.jpText}');
      }
    } else {
      buffer.write(turn.jpText);
    }

    await TextExportService.copyToClipboard(buffer.toString());
    if (!context.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Copied ${turn.speaker} turn.'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final speakerInk = washi.inkForSpeaker(turn.speaker);
    final timestamp = TranscriptFormatter.formatTimestamp(turn.startSec);
    final isCompact = windowSizeClassOf(context).isCompact;

    if (isCompact) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _SpeakerPill(speaker: turn.speaker, speakerInk: speakerInk),
                const SizedBox(width: 8),
                Text(
                  timestamp,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 11,
                    color: washi.inkMuted,
                  ),
                ),
                const Spacer(),
                _CopyTurnButton(onPressed: () => unawaited(_copyTurn(context))),
              ],
            ),
            const SizedBox(height: 8),
            _TurnTranscriptBody(
              turn: turn,
              speakerInk: speakerInk,
              showJapanese: showJapanese,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SpeakerPill(speaker: turn.speaker, speakerInk: speakerInk),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Text(
                    timestamp,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 11,
                      color: washi.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _TurnTranscriptBody(
              turn: turn,
              speakerInk: speakerInk,
              showJapanese: showJapanese,
            ),
          ),
          const SizedBox(width: 4),
          _CopyTurnButton(onPressed: () => unawaited(_copyTurn(context))),
        ],
      ),
    );
  }
}

class _SpeakerPill extends StatelessWidget {
  const _SpeakerPill({required this.speaker, required this.speakerInk});

  final String speaker;
  final Color speakerInk;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: speakerInk.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: speakerInk.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: speakerInk,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              speaker,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: speakerInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnTranscriptBody extends StatelessWidget {
  const _TurnTranscriptBody({
    required this.turn,
    required this.speakerInk,
    required this.showJapanese,
  });

  final ConversationTurn turn;
  final Color speakerInk;
  final bool showJapanese;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final hasSecondaryOriginal =
        showJapanese && turn.jpText.isNotEmpty && turn.jpText != turn.enText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(
          turn.enText.isNotEmpty ? turn.enText : turn.jpText,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: washi.inkPrimary,
          ),
        ),
        if (hasSecondaryOriginal) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsetsDirectional.only(
              start: 10,
              top: 2,
              bottom: 2,
            ),
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(
                  color: speakerInk.withValues(alpha: 0.4),
                  width: 2,
                ),
              ),
            ),
            child: SelectableText(
              turn.jpText,
              style: GoogleFonts.notoSansJp(
                fontSize: 13.5,
                height: 1.6,
                color: washi.inkSecondary,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CopyTurnButton extends StatelessWidget {
  const _CopyTurnButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return IconButton(
      tooltip: 'Copy turn',
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.copy_rounded, size: 16, color: washi.inkMuted),
    );
  }
}
