import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/services/app_update_service.dart';
import 'package:koto_live/core/services/text_export_service.dart';
import 'package:koto_live/core/services/window_overlay_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/presentation/live_session_notifier.dart';
import 'package:koto_live/features/live_session/presentation/widgets/recorder_control_bar.dart';
import 'package:koto_live/features/live_session/presentation/widgets/speaker_turn_row.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Main Live Studio screen displaying continuous Washi editorial bilingual script.
class LiveSessionScreen extends ConsumerStatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(appUpdateProvider.notifier)
            .checkForUpdates(silentIfUpToDate: true),
      );
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      unawaited(
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  Future<void> _copyExport(String label, String content) async {
    final messenger = ScaffoldMessenger.of(context);
    await TextExportService.copyToClipboard(content);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Copied $label to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveSessionProvider);
    final showJp = ref.watch(
      settingsProvider.select((s) => s.settings.showJapanese),
    );
    final washi = context.washi;

    ref.listen<int>(
      liveSessionProvider.select((s) => s.turns.length),
      (_, _) => _scrollToBottom(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Koto Live Studio'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: washi.hairline),
        ),
        actions: [
          if (ref.read(overlayModeProvider.notifier).isSupported)
            TextButton.icon(
              onPressed: () {
                unawaited(
                  ref.read(overlayModeProvider.notifier).enterMiniMode(),
                );
              },
              icon: const Icon(Icons.picture_in_picture_alt_rounded, size: 18),
              label: const Text('Mini Overlay'),
            ),
          TextButton.icon(
            onPressed: () {
              unawaited(
                ref.read(settingsProvider.notifier).toggleShowJapanese(),
              );
            },
            icon: Icon(
              showJp ? Icons.translate_rounded : Icons.subtitles_off_outlined,
              size: 18,
            ),
            label: Text(showJp ? 'Original + Trans' : 'Trans Only'),
          ),
          if (live.turns.isNotEmpty) ...[
            PopupMenuButton<String>(
              tooltip: 'Copy transcript',
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              onSelected: (choice) {
                final turns = live.turns;
                switch (choice) {
                  case 'bilingual':
                    unawaited(
                      _copyExport(
                        'Bilingual Transcript',
                        TranscriptFormatter.toBilingualText(
                          'Live Session',
                          turns,
                        ),
                      ),
                    );
                  case 'jp':
                    unawaited(
                      _copyExport(
                        'Japanese Transcript',
                        TranscriptFormatter.toJapaneseText(turns),
                      ),
                    );
                  case 'en':
                    unawaited(
                      _copyExport(
                        'English Transcript',
                        TranscriptFormatter.toEnglishText(turns),
                      ),
                    );
                  case 'srt_en':
                    unawaited(
                      _copyExport(
                        'English SRT',
                        TranscriptFormatter.toSrt(turns, japanese: false),
                      ),
                    );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'bilingual',
                  child: Text('Copy Bilingual (JP + EN)'),
                ),
                PopupMenuItem(value: 'en', child: Text('Copy English Only')),
                PopupMenuItem(value: 'jp', child: Text('Copy Japanese Only')),
                PopupMenuItem(value: 'srt_en', child: Text('Copy English SRT')),
              ],
            ),
            IconButton(
              tooltip: 'Clear transcript',
              onPressed: live.isRecording
                  ? null
                  : () => ref
                        .read(liveSessionProvider.notifier)
                        .clearTranscript(),
              icon: const Icon(Icons.delete_sweep_outlined, size: 20),
            ),
          ],
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          const _UpdateAvailableBanner(),
          if (live.errorMessage != null)
            _ErrorBanner(message: live.errorMessage!),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: live.turns.isEmpty
                    ? _EmptyStudioState(
                        isRecording: live.isRecording,
                        statusMessage: live.statusMessage,
                      )
                    : ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 24,
                          vertical: 20,
                        ),
                        itemCount: live.turns.length,
                        separatorBuilder: (_, _) =>
                            Divider(color: washi.hairline),
                        itemBuilder: (context, index) => SpeakerTurnRow(
                          turn: live.turns[index],
                          showJapanese: showJp,
                        ),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 20,
              vertical: 6,
            ),
            child: Row(
              children: [
                if (live.isTranslating)
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: washi.vermilion,
                    ),
                  ),
                if (live.isTranslating) const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    live.statusMessage,
                    style: Theme.of(context).textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (live.speakerCount > 0)
                  Text(
                    '${live.speakerCount} speaker${live.speakerCount == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          ),
          RecorderControlBar(
            isRecording: live.isRecording,
            isPaused: live.isPaused,
            isSaving: live.isSaving,
            audioLevel: live.audioLevel,
            devices: live.inputDevices,
            selectedDeviceId: live.selectedDeviceId,
            onToggleRecord: () {
              final notifier = ref.read(liveSessionProvider.notifier);
              unawaited(
                live.isRecording
                    ? notifier.stopAndSave()
                    : notifier.startRecording(),
              );
            },
            onTogglePause: () {
              unawaited(ref.read(liveSessionProvider.notifier).togglePause());
            },
            onSelectDevice: (id) {
              ref.read(liveSessionProvider.notifier).selectDevice(id);
            },
            onRefreshDevices: () {
              unawaited(
                ref.read(liveSessionProvider.notifier).refreshDevices(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _UpdateAvailableBanner extends ConsumerWidget {
  const _UpdateAvailableBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdateProvider);
    final newer = update.availableUpdate;
    if (newer == null) return const SizedBox.shrink();
    final washi = context.washi;

    return Container(
      width: double.infinity,
      color: washi.vermilionSoft,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 18,
        vertical: 8,
      ),
      child: Row(
        children: [
          Icon(Icons.new_releases_outlined, size: 18, color: washi.vermilion),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "Koto Live ${newer.version} is available ? check Settings for What's New.",
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: washi.inkPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: update.isDownloading
                ? null
                : () {
                    unawaited(
                      ref
                          .read(appUpdateProvider.notifier)
                          .installAvailableUpdate(),
                    );
                  },
            child: Text(update.isDownloading ? 'Downloading...' : 'Update Now'),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Container(
      width: double.infinity,
      color: washi.vermilionSoft,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 20,
        vertical: 10,
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: washi.vermilion),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: washi.inkPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStudioState extends StatelessWidget {
  const _EmptyStudioState({
    required this.isRecording,
    required this.statusMessage,
  });

  final bool isRecording;
  final String statusMessage;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Padding(
      padding: const EdgeInsetsDirectional.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isRecording ? washi.vermilionSoft : washi.paperElevated,
              shape: BoxShape.circle,
              border: Border.all(
                color: isRecording ? washi.vermilion : washi.hairline,
              ),
            ),
            child: Icon(
              isRecording ? Icons.graphic_eq_rounded : Icons.edit_note_rounded,
              color: isRecording ? washi.vermilion : washi.inkSecondary,
              size: 24,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isRecording
                ? 'Listening for speech...'
                : 'A quiet page for live Japanese -> English.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            isRecording
                ? 'Consecutive speech from the same speaker appends cleanly in one paragraph. New lines start only when another speaker joins.'
                : statusMessage,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
