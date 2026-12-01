import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';

/// Editorial stationery script row for one continuous speaker turn.
class SpeakerTurnRow extends StatelessWidget {
  const SpeakerTurnRow({
    required this.turn,
    required this.showJapanese,
    super.key,
  });

  final ConversationTurn turn;
  final bool showJapanese;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final speakerInk = washi.inkForSpeaker(turn.speaker);
    final timestamp = TranscriptFormatter.formatTimestamp(turn.startSec);

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: speakerInk,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        turn.speaker,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: speakerInk,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 14),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  turn.enText.isNotEmpty ? turn.enText : turn.jpText,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontSize: 16,
                        height: 1.55,
                        color: washi.inkPrimary,
                      ),
                ),
                if (showJapanese &&
                    turn.jpText.isNotEmpty &&
                    turn.jpText != turn.enText) ...[
                  const SizedBox(height: 6),
                  SelectableText(
                    turn.jpText,
                    style: GoogleFonts.notoSansJp(
                      fontSize: 13.5,
                      height: 1.6,
                      color: washi.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
