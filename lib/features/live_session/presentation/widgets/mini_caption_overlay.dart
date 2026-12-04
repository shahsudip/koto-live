import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:koto_live/core/services/window_overlay_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/presentation/live_session_notifier.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Compact, draggable, transparent floating live-speech box that sits over meetings or movies.
class MiniCaptionOverlay extends ConsumerStatefulWidget {
  const MiniCaptionOverlay({super.key});

  @override
  ConsumerState<MiniCaptionOverlay> createState() => _MiniCaptionOverlayState();
}

class _MiniCaptionOverlayState extends ConsumerState<MiniCaptionOverlay> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients || !mounted) return;
      final motion = context.washiMotion;
      final duration = motion.resolve(context, motion.fast);
      if (duration == Duration.zero) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        return;
      }
      unawaited(
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: duration,
          curve: motion.standardCurve,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRecording = ref.watch(
      liveSessionProvider.select((s) => s.isRecording),
    );
    final isPaused = ref.watch(liveSessionProvider.select((s) => s.isPaused));
    final isSaving = ref.watch(liveSessionProvider.select((s) => s.isSaving));
    final turns = ref.watch(liveSessionProvider.select((s) => s.turns));
    final interim = ref.watch(
      liveSessionProvider.select((s) => s.interimTranscript),
    );
    final errorMessage = ref.watch(
      liveSessionProvider.select((s) => s.errorMessage),
    );
    final overlay = ref.watch(overlayModeProvider);
    final showOriginal = ref.watch(
      settingsProvider.select((s) => s.settings.showJapanese),
    );
    final washi = context.washi;

    ref
      ..listen<int>(
        liveSessionProvider.select((s) => s.turns.length),
        (_, _) => _scrollToEnd(),
      )
      ..listen<String>(
        liveSessionProvider.select(
          (s) => s.turns.isEmpty ? '' : s.turns.last.enText,
        ),
        (_, _) => _scrollToEnd(),
      );

    final latestTurn = turns.isEmpty ? null : turns.last;

    return Scaffold(
      backgroundColor: washi.paper,
      body: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: washi.hairlineStrong),
        ),
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                unawaited(
                  ref.read(overlayModeProvider.notifier).startWindowDrag(),
                );
              },
              child: Container(
                height: 38,
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: washi.paperElevated,
                  border: Border(bottom: BorderSide(color: washi.hairline)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.drag_indicator_rounded,
                      size: 16,
                      color: washi.inkMuted,
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isRecording && !isPaused
                            ? washi.vermilion
                            : washi.inkMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        latestTurn != null
                            ? latestTurn.speaker
                            : (isRecording ? 'Listening...' : 'Koto Live'),
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: latestTurn != null
                                  ? washi.inkForSpeaker(latestTurn.speaker)
                                  : washi.inkSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.opacity_rounded,
                      size: 14,
                      color: washi.inkMuted,
                    ),
                    SizedBox(
                      width: 70,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: overlay.opacity,
                          min: 0.40,
                          activeColor: washi.vermilion,
                          onChanged: (v) {
                            unawaited(
                              ref
                                  .read(overlayModeProvider.notifier)
                                  .setOpacity(v),
                            );
                          },
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: showOriginal
                          ? 'Hide Original Text'
                          : 'Show Original Text',
                      iconSize: 17,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () {
                        unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .toggleShowJapanese(),
                        );
                      },
                      icon: Icon(
                        showOriginal
                            ? Icons.translate_rounded
                            : Icons.subtitles_off_outlined,
                        color: washi.inkSecondary,
                      ),
                    ),
                    IconButton(
                      tooltip: isRecording
                          ? 'Stop & Archive'
                          : 'Start Listening',
                      iconSize: 18,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: isSaving
                          ? null
                          : () {
                              final n = ref.read(liveSessionProvider.notifier);
                              unawaited(
                                isRecording
                                    ? n.stopAndSave()
                                    : n.startRecording(),
                              );
                            },
                      icon: Icon(
                        isRecording
                            ? Icons.stop_rounded
                            : Icons.fiber_manual_record_rounded,
                        color: isRecording ? washi.inkPrimary : washi.vermilion,
                      ),
                    ),
                    if (isRecording)
                      IconButton(
                        tooltip: isPaused ? 'Resume' : 'Pause',
                        iconSize: 18,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                        onPressed: () {
                          unawaited(
                            ref
                                .read(liveSessionProvider.notifier)
                                .togglePause(),
                          );
                        },
                        icon: Icon(
                          isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          color: washi.inkPrimary,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Expand to full studio',
                      iconSize: 18,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () {
                        unawaited(
                          ref.read(overlayModeProvider.notifier).exitMiniMode(),
                        );
                      },
                      icon: Icon(
                        Icons.open_in_full_rounded,
                        color: washi.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: latestTurn == null && interim.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 16,
                        ),
                        child: Text(
                          errorMessage ??
                              (isRecording
                                  ? 'Listening for live speech...'
                                  : 'Click the red dot to start live captions.'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      controller: _scrollCtrl,
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (latestTurn != null) ...[
                            SelectableText(
                              latestTurn.enText.isNotEmpty
                                  ? latestTurn.enText
                                  : latestTurn.jpText,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(
                                    fontSize: 15.5,
                                    height: 1.45,
                                    fontWeight: FontWeight.w500,
                                    color: washi.inkPrimary,
                                  ),
                            ),
                            if (showOriginal &&
                                latestTurn.jpText.isNotEmpty &&
                                latestTurn.jpText != latestTurn.enText) ...[
                              const SizedBox(height: 6),
                              SelectableText(
                                latestTurn.jpText,
                                style: GoogleFonts.notoSansJp(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: washi.inkSecondary,
                                ),
                              ),
                            ],
                          ],
                          if (interim.isNotEmpty) ...[
                            if (latestTurn != null) const SizedBox(height: 6),
                            Text(
                              interim,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: washi.inkSecondary,
                                    fontStyle: FontStyle.italic,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
