import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/services/app_permission_service.dart';
import 'package:koto_live/core/services/app_update_service.dart';
import 'package:koto_live/core/services/text_export_service.dart';
import 'package:koto_live/core/services/window_overlay_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/presentation/live_session_notifier.dart';
import 'package:koto_live/features/live_session/presentation/widgets/permission_setup_sheet.dart';
import 'package:koto_live/features/live_session/presentation/widgets/recorder_control_bar.dart';
import 'package:koto_live/features/live_session/presentation/widgets/speaker_turn_row.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/presentation/sessions_screen.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';
import 'package:koto_live/features/settings/presentation/settings_screen.dart';

/// Main native Studio screen displaying the continuous Washi editorial bilingual script.
class LiveSessionScreen extends ConsumerStatefulWidget {
  const LiveSessionScreen({super.key});

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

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
      unawaited(_checkInitialPermissions());
    });
  }

  Future<void> _checkInitialPermissions() async {
    final perm = ref.read(appPermissionProvider);
    if (!perm.isMobileRuntime || perm.promptedThisSession) return;
    final status = await ref.read(permissionGatewayProvider).checkStatus();
    if (!mounted) return;
    if (!status.allRequiredGranted) {
      ref.read(appPermissionProvider.notifier).markPrompted();
      await PermissionSetupSheet.showIfNeeded(
        context,
        ref,
        requireStorage: true,
      );
    }
  }

  Future<void> _handleToggleRecord(bool isRecording) async {
    final notifier = ref.read(liveSessionProvider.notifier);
    if (isRecording) {
      await notifier.stopAndSave();
      return;
    }
    final ok = await PermissionSetupSheet.showIfNeeded(context, ref);
    if (!mounted || !ok) return;
    await notifier.startRecording();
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

  void _openSessions() {
    final isCompact = MediaQuery.sizeOf(context).width < 640;
    if (!isCompact) {
      _scaffoldKey.currentState?.openEndDrawer();
      return;
    }
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: context.washi.paper,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.88,
          child: Column(
            children: [
              _ModalHeader(
                title: 'Saved Sessions',
                onClose: () => Navigator.of(ctx).pop(),
              ),
              const Expanded(child: SessionsScreen()),
            ],
          ),
        ),
      ),
    );
  }

  void _openSettings() {
    final isCompact = MediaQuery.sizeOf(context).width < 640;
    if (isCompact) {
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: context.washi.paper,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (ctx) => SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.90,
            child: const ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              child: SettingsScreen(),
            ),
          ),
        ),
      );
      return;
    }

    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: ctx.washi.paper,
          insetPadding: const EdgeInsets.all(24),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: ctx.washi.hairline),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
            child: const SettingsScreen(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRecording = ref.watch(
      liveSessionProvider.select((s) => s.isRecording),
    );
    final isPaused = ref.watch(
      liveSessionProvider.select((s) => s.isPaused),
    );
    final isSaving = ref.watch(
      liveSessionProvider.select((s) => s.isSaving),
    );
    final turns = ref.watch(
      liveSessionProvider.select((s) => s.turns),
    );
    final errorMessage = ref.watch(
      liveSessionProvider.select((s) => s.errorMessage),
    );
    final statusMessage = ref.watch(
      liveSessionProvider.select((s) => s.statusMessage),
    );
    final showJp = ref.watch(
      settingsProvider.select((s) => s.settings.showJapanese),
    );
    final hasKey = ref.watch(
      settingsProvider.select((s) => s.settings.hasApiKey),
    );
    final hasUpdate = ref.watch(
      appUpdateProvider.select((s) => s.availableUpdate != null),
    );
    final washi = context.washi;
    final isCompact = MediaQuery.sizeOf(context).width < 640;
    final notifier = ref.read(liveSessionProvider.notifier);
    final supportsMiniOverlay = ref
        .read(overlayModeProvider.notifier)
        .isSupported;

    ref.listen<int>(
      liveSessionProvider.select((s) => s.turns.length),
      (prev, next) {
        if (next > (prev ?? 0)) _scrollToBottom();
      },
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: washi.paper,
      endDrawer: isCompact
          ? null
          : Drawer(
              width: 520,
              backgroundColor: washi.paper,
              child: SafeArea(
                child: Column(
                  children: [
                    _ModalHeader(
                      title: 'Saved Sessions',
                      onClose: () => Navigator.of(context).pop(),
                    ),
                    const Expanded(child: SessionsScreen()),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            _NativeStudioToolbar(
              isRecording: isRecording,
              isPaused: isPaused,
              showJapanese: showJp,
              hasTurns: turns.isNotEmpty,
              supportsMiniOverlay: supportsMiniOverlay,
              updateAvailable: hasUpdate,
              onToggleJapanese: () {
                unawaited(
                  ref.read(settingsProvider.notifier).toggleShowJapanese(),
                );
              },
              onEnterMiniOverlay: () {
                unawaited(
                  ref.read(overlayModeProvider.notifier).enterMiniMode(),
                );
              },
              onOpenSessions: _openSessions,
              onOpenSettings: _openSettings,
              onCopyBilingual: () {
                unawaited(
                  _copyExport(
                    'Bilingual Transcript',
                    TranscriptFormatter.toBilingualText(
                      'Live Session',
                      turns,
                    ),
                  ),
                );
              },
              onCopyJapanese: () {
                unawaited(
                  _copyExport(
                    'Japanese Transcript',
                    TranscriptFormatter.toJapaneseText(turns),
                  ),
                );
              },
              onCopyEnglish: () {
                unawaited(
                  _copyExport(
                    'English Transcript',
                    TranscriptFormatter.toEnglishText(turns),
                  ),
                );
              },
              onCopySrtEnglish: () {
                unawaited(
                  _copyExport(
                    'English SRT',
                    TranscriptFormatter.toSrt(turns, japanese: false),
                  ),
                );
              },
              onClear: isRecording ? null : notifier.clearTranscript,
            ),
            const _UpdateAvailableBanner(),
            if (!hasKey) _MissingKeyBanner(onOpenSettings: _openSettings),
            if (errorMessage != null) _ErrorBanner(message: errorMessage),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: turns.isEmpty
                      ? _EmptyStudioState(
                          isRecording: isRecording,
                          statusMessage: statusMessage,
                          hasKey: hasKey,
                          onOpenSettings: _openSettings,
                        )
                      : ListView.separated(
                          controller: _scrollController,
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 24,
                            vertical: 20,
                          ),
                          itemCount: turns.length,
                          separatorBuilder: (_, _) =>
                              Divider(color: washi.hairline),
                          itemBuilder: (context, index) => SpeakerTurnRow(
                            turn: turns[index],
                            showJapanese: showJp,
                          ),
                        ),
                ),
              ),
            ),
            Consumer(
              builder: (context, ref, _) {
                final interim = ref.watch(
                  liveSessionProvider.select((s) => s.interimTranscript),
                );
                if (interim.isEmpty) return const SizedBox.shrink();
                return Container(
                  width: double.infinity,
                  color: washi.paperElevated,
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.hearing_rounded,
                        size: 15,
                        color: washi.vermilion,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          interim,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: washi.inkSecondary,
                                fontStyle: FontStyle.italic,
                              ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (statusMessage.isNotEmpty && (isRecording || isSaving))
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.graphic_eq_rounded,
                      size: 15,
                      color: isRecording ? washi.vermilion : washi.inkSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        statusMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: washi.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Consumer(
              builder: (context, ref, _) {
                final audioLevel = ref.watch(
                  liveSessionProvider.select((s) => s.audioLevel),
                );
                final elapsedSeconds = ref.watch(
                  liveSessionProvider.select((s) => s.elapsedSeconds),
                );
                final devices = ref.watch(
                  liveSessionProvider.select((s) => s.inputDevices),
                );
                final selectedDeviceId = ref.watch(
                  liveSessionProvider.select((s) => s.selectedDeviceId),
                );
                return RecorderControlBar(
                  isRecording: isRecording,
                  isPaused: isPaused,
                  isSaving: isSaving,
                  audioLevel: audioLevel,
                  elapsedLabel:
                      '${(elapsedSeconds ~/ 60).toString().padLeft(2, '0')}:${(elapsedSeconds % 60).toString().padLeft(2, '0')}',
                  devices: devices,
                  selectedDeviceId: selectedDeviceId,
                  onToggleRecord: () {
                    unawaited(_handleToggleRecord(isRecording));
                  },
                  onTogglePause: () {
                    unawaited(notifier.togglePause());
                  },
                  onSelectDevice: notifier.selectDevice,
                  onRefreshDevices: () {
                    unawaited(notifier.refreshDevices());
                  },
                  onOpenSessions: _openSessions,
                  onOpenSettings: _openSettings,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NativeStudioToolbar extends StatelessWidget {
  const _NativeStudioToolbar({
    required this.isRecording,
    required this.isPaused,
    required this.showJapanese,
    required this.hasTurns,
    required this.supportsMiniOverlay,
    required this.updateAvailable,
    required this.onToggleJapanese,
    required this.onEnterMiniOverlay,
    required this.onOpenSessions,
    required this.onOpenSettings,
    required this.onCopyBilingual,
    required this.onCopyJapanese,
    required this.onCopyEnglish,
    required this.onCopySrtEnglish,
    required this.onClear,
  });

  final bool isRecording;
  final bool isPaused;
  final bool showJapanese;
  final bool hasTurns;
  final bool supportsMiniOverlay;
  final bool updateAvailable;
  final VoidCallback onToggleJapanese;
  final VoidCallback onEnterMiniOverlay;
  final VoidCallback onOpenSessions;
  final VoidCallback onOpenSettings;
  final VoidCallback onCopyBilingual;
  final VoidCallback onCopyJapanese;
  final VoidCallback onCopyEnglish;
  final VoidCallback onCopySrtEnglish;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final isCompact = MediaQuery.sizeOf(context).width < 640;

    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: washi.paperElevated,
        border: Border(bottom: BorderSide(color: washi.hairline)),
      ),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 14,
        vertical: 6,
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: washi.vermilion,
              borderRadius: BorderRadius.circular(7),
            ),
            alignment: Alignment.center,
            child: const Text(
              '\u8a00',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Koto Live',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: washi.inkPrimary,
            ),
          ),
          if (isRecording) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: isPaused ? washi.paper : washi.vermilionSoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isPaused ? washi.hairline : washi.vermilion,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: isPaused ? washi.inkSecondary : washi.vermilion,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isPaused ? 'PAUSED' : 'LIVE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isPaused ? washi.inkSecondary : washi.vermilion,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Spacer(),
          OutlinedButton(
            onPressed: onToggleJapanese,
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              side: BorderSide(color: washi.hairline),
            ),
            child: Text(
              showJapanese ? 'JP + EN' : 'EN Only',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: washi.inkPrimary,
              ),
            ),
          ),
          if (hasTurns) ...[
            const SizedBox(width: 4),
            PopupMenuButton<String>(
              tooltip: 'Copy transcript',
              icon: Icon(
                Icons.ios_share_rounded,
                size: 19,
                color: washi.inkSecondary,
              ),
              onSelected: (choice) {
                switch (choice) {
                  case 'bilingual':
                    onCopyBilingual();
                  case 'en':
                    onCopyEnglish();
                  case 'jp':
                    onCopyJapanese();
                  case 'srt_en':
                    onCopySrtEnglish();
                  case 'clear':
                    onClear?.call();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'bilingual',
                  child: Text('Copy Bilingual (JP + EN)'),
                ),
                const PopupMenuItem(
                  value: 'en',
                  child: Text('Copy English Only'),
                ),
                const PopupMenuItem(
                  value: 'jp',
                  child: Text('Copy Japanese Only'),
                ),
                const PopupMenuItem(
                  value: 'srt_en',
                  child: Text('Copy English SRT'),
                ),
                if (onClear != null)
                  const PopupMenuItem(
                    value: 'clear',
                    child: Text('Clear Current Script'),
                  ),
              ],
            ),
          ],
          if (supportsMiniOverlay) ...[
            const SizedBox(width: 2),
            IconButton(
              tooltip: 'Mini Overlay',
              onPressed: onEnterMiniOverlay,
              icon: Icon(
                Icons.picture_in_picture_alt_rounded,
                size: 20,
                color: washi.inkSecondary,
              ),
            ),
          ],
          if (!isCompact) ...[
            IconButton(
              tooltip: 'Saved Sessions',
              onPressed: onOpenSessions,
              icon: Icon(
                Icons.history_rounded,
                size: 20,
                color: washi.inkSecondary,
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: 'Settings',
                  onPressed: onOpenSettings,
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: washi.inkSecondary,
                  ),
                ),
                if (updateAvailable)
                  PositionedDirectional(
                    end: 8,
                    top: 8,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: washi.vermilion,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ModalHeader extends StatelessWidget {
  const _ModalHeader({
    required this.title,
    required this.onClose,
  });

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 12, 12),
      decoration: BoxDecoration(
        color: washi.paperElevated,
        border: Border(bottom: BorderSide(color: washi.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: washi.inkPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: washi.inkSecondary),
          ),
        ],
      ),
    );
  }
}

class _MissingKeyBanner extends StatelessWidget {
  const _MissingKeyBanner({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Container(
      width: double.infinity,
      color: washi.paperElevated,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      child: Row(
        children: [
          Icon(Icons.key_rounded, size: 16, color: washi.vermilion),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Add your Google AI Studio (AIza...) key in Settings to start live Japanese-to-English translation.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: washi.inkPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onOpenSettings,
            child: const Text('Open Settings'),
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
              "Koto Live ${newer.version} is available -- open Settings for What's New.",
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
    required this.hasKey,
    required this.onOpenSettings,
  });

  final bool isRecording;
  final String statusMessage;
  final bool hasKey;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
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
                isRecording
                    ? Icons.graphic_eq_rounded
                    : Icons.edit_note_rounded,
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
            if (!hasKey) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.key_rounded, size: 16),
                label: const Text('Configure API Key'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
