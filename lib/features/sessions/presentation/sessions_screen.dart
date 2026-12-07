import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/layout/window_size_class.dart';
import 'package:koto_live/core/services/text_export_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/data/studio_audio_enhancer.dart';
import 'package:koto_live/features/live_session/presentation/live_session_notifier.dart';
import 'package:koto_live/features/live_session/presentation/widgets/speaker_turn_row.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:koto_live/features/sessions/presentation/sessions_notifier.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Responsive master-detail Archive screen for reviewing, renaming, & exporting saved conversations.
class SessionsScreen extends ConsumerStatefulWidget {
  const SessionsScreen({super.key});

  @override
  ConsumerState<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends ConsumerState<SessionsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _selectedId;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyText(String label, String content) async {
    final messenger = ScaffoldMessenger.of(context);
    final hapticsEnabled = ref.read(settingsProvider).settings.hapticsEnabled;
    context.washiHaptics.fire(
      context.washiHaptics.select,
      enabled: hapticsEnabled,
    );
    await TextExportService.copyToClipboard(content);
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Copied $label to clipboard.')),
      );
  }

  Future<void> _renameSession(MeetingSession session) async {
    final controller = TextEditingController(text: session.title);
    final updatedTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename Session'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Session title',
            hintText: 'e.g., Weekly Engineering Sync',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (!mounted || updatedTitle == null || updatedTitle.trim().isEmpty) return;
    await ref
        .read(sessionsProvider.notifier)
        .renameSession(session.id, updatedTitle.trim());
  }

  void _deleteWithUndo(MeetingSession session) {
    final messenger = ScaffoldMessenger.of(context);
    final hapticsEnabled = ref.read(settingsProvider).settings.hapticsEnabled;
    context.washiHaptics.fire(
      context.washiHaptics.commit,
      enabled: hapticsEnabled,
    );
    unawaited(ref.read(sessionsProvider.notifier).deleteSession(session.id));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted "${session.title}".'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              unawaited(
                ref.read(sessionsProvider.notifier).saveSession(session),
              );
            },
          ),
        ),
      );
  }

  List<MeetingSession> _filterSessions(List<MeetingSession> all) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where((s) {
          if (s.title.toLowerCase().contains(q) ||
              s.summary.toLowerCase().contains(q)) {
            return true;
          }
          return s.turns.any(
            (t) =>
                t.enText.toLowerCase().contains(q) ||
                t.jpText.toLowerCase().contains(q) ||
                t.speaker.toLowerCase().contains(q),
          );
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final allSessions = ref.watch(sessionsProvider);
    final sessions = _filterSessions(allSessions);
    final hapticsEnabled = ref.watch(
      settingsProvider.select((s) => s.settings.hapticsEnabled),
    );
    final washi = context.washi;
    final isWide = windowSizeClassOf(context).isExpandedOrWider;

    MeetingSession? selected;
    if (sessions.isNotEmpty) {
      selected = sessions.firstWhere(
        (s) => s.id == _selectedId,
        orElse: () => sessions.first,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Saved Sessions'),
            if (allSessions.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: washi.paperSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: washi.hairline),
                ),
                child: Text(
                  '${sessions.length}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: washi.inkPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(allSessions.isEmpty ? 1 : 60),
          child: Column(
            children: [
              if (allSessions.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      hintText: 'Search transcripts, speakers, or summaries...',
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 17),
                            ),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
              Divider(height: 1, color: washi.hairline),
            ],
          ),
        ),
      ),
      body: allSessions.isEmpty
          ? const _ArchiveEmptyState()
          : sessions.isEmpty
          ? _ArchiveNoMatchesState(
              query: _searchQuery,
              onClearSearch: () {
                _searchCtrl.clear();
                setState(() => _searchQuery = '');
              },
            )
          : isWide
          ? Row(
              children: [
                SizedBox(
                  width: 330,
                  child: _SessionList(
                    sessions: sessions,
                    selectedId: selected?.id,
                    onSelect: (id) => setState(() => _selectedId = id),
                    onRename: (session) => unawaited(_renameSession(session)),
                    onDelete: _deleteWithUndo,
                  ),
                ),
                VerticalDivider(width: 1, color: washi.hairline),
                Expanded(
                  child: selected == null
                      ? const SizedBox.shrink()
                      : _SessionDetail(
                          session: selected,
                          hapticsEnabled: hapticsEnabled,
                          onCopy: _copyText,
                          onRename: () => unawaited(_renameSession(selected!)),
                        ),
                ),
              ],
            )
          : _SessionList(
              sessions: sessions,
              selectedId: null,
              onSelect: (id) {
                final match = sessions.firstWhere((s) => s.id == id);
                unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _SessionDetailPage(
                        sessionId: match.id,
                        onCopy: _copyText,
                        onRename: _renameSession,
                      ),
                    ),
                  ),
                );
              },
              onRename: (session) => unawaited(_renameSession(session)),
              onDelete: _deleteWithUndo,
            ),
    );
  }
}

class _SessionDetailPage extends ConsumerWidget {
  const _SessionDetailPage({
    required this.sessionId,
    required this.onCopy,
    required this.onRename,
  });

  final String sessionId;
  final Future<void> Function(String label, String content) onCopy;
  final Future<void> Function(MeetingSession session) onRename;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);
    final hapticsEnabled = ref.watch(
      settingsProvider.select((s) => s.settings.hapticsEnabled),
    );
    final match = sessions.where((s) => s.id == sessionId).firstOrNull;
    if (match == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Session')),
        body: const Center(child: Text('Session no longer available.')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(match.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Rename session',
            onPressed: () => unawaited(onRename(match)),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
        ],
      ),
      body: _SessionDetail(
        session: match,
        hapticsEnabled: hapticsEnabled,
        onCopy: onCopy,
        onRename: () => unawaited(onRename(match)),
      ),
    );
  }
}

class _ArchiveEmptyState extends StatelessWidget {
  const _ArchiveEmptyState();

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: washi.paperElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: washi.hairline),
                ),
                child: Icon(
                  Icons.auto_stories_outlined,
                  size: 28,
                  color: washi.inkMuted,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'No archived transcripts yet',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Record a meeting, YouTube talk, or movie in Live Studio and tap Stop & Enhance to archive it here.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArchiveNoMatchesState extends StatelessWidget {
  const _ArchiveNoMatchesState({
    required this.query,
    required this.onClearSearch,
  });

  final String query;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 36, color: washi.inkMuted),
            const SizedBox(height: 12),
            Text(
              'No matches for "$query"',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Try another keyword, speaker name, or clear your search filter.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onClearSearch,
              icon: const Icon(Icons.close_rounded, size: 17),
              label: const Text('Clear search'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionList extends StatelessWidget {
  const _SessionList({
    required this.sessions,
    required this.selectedId,
    required this.onSelect,
    required this.onRename,
    required this.onDelete,
  });

  final List<MeetingSession> sessions;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<MeetingSession> onRename;
  final ValueChanged<MeetingSession> onDelete;

  String _previewFor(MeetingSession s) {
    final summary = s.summary.trim();
    if (summary.isNotEmpty) return summary.replaceAll('\n', ' ');
    if (s.turns.isEmpty) return 'No speech turns recorded.';
    final first = s.turns.first;
    return first.enText.isNotEmpty ? first.enText : first.jpText;
  }

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return ListView.separated(
      padding: const EdgeInsetsDirectional.all(14),
      itemCount: sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final s = sessions[index];
        final isSelected = s.id == selectedId;
        final preview = _previewFor(s);
        return Material(
          key: ValueKey(s.id),
          color: isSelected ? washi.vermilionSoft : washi.paperElevated,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelect(s.id),
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? washi.vermilion : washi.hairline,
                  width: isSelected ? 1.4 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            if (s.isEnhanced) ...[
                              const SizedBox(width: 6),
                              const _EnhancedBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontSize: 13,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${s.turns.length} turn${s.turns.length == 1 ? '' : 's'} · ${s.speakerCount} speaker${s.speakerCount == 1 ? '' : 's'}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Session actions',
                    icon: Icon(
                      Icons.more_vert_rounded,
                      size: 19,
                      color: washi.inkMuted,
                    ),
                    onSelected: (choice) {
                      switch (choice) {
                        case 'rename':
                          onRename(s);
                        case 'delete':
                          onDelete(s);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.edit_outlined, size: 18),
                          title: Text('Rename'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.delete_outline_rounded, size: 18),
                          title: Text('Delete'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EnhancedBadge extends StatelessWidget {
  const _EnhancedBadge();

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 7,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: washi.successSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: washi.success.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 11, color: washi.success),
          const SizedBox(width: 4),
          Text(
            'Enhanced',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: washi.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionDetail extends ConsumerStatefulWidget {
  const _SessionDetail({
    required this.session,
    required this.hapticsEnabled,
    required this.onCopy,
    required this.onRename,
  });

  final MeetingSession session;
  final bool hapticsEnabled;
  final Future<void> Function(String label, String content) onCopy;
  final VoidCallback onRename;

  @override
  ConsumerState<_SessionDetail> createState() => _SessionDetailState();
}

class _SessionDetailState extends ConsumerState<_SessionDetail> {
  bool _showOriginal = true;
  bool _enhancing = false;

  Future<void> _showEnhanceSheet() async {
    final selected = await showModalBottomSheet<AudioEnhanceProfile>(
      context: context,
      useSafeArea: true,
      backgroundColor: context.washi.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enhance Audio & Regenerate Script',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Levels quiet and loud speakers into enhanced_audio.wav and re-transcribes cleanly.',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: ctx.washi.inkSecondary,
              ),
            ),
            const SizedBox(height: 12),
            for (final profile in AudioEnhanceProfile.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  profile == AudioEnhanceProfile.maxQuietVoice
                      ? Icons.hearing_rounded
                      : (profile == AudioEnhanceProfile.noisyRoom
                            ? Icons.noise_aware_rounded
                            : Icons.graphic_eq_rounded),
                  color: ctx.washi.vermilion,
                ),
                title: Text(profile.label),
                subtitle: Text(profile.description),
                onTap: () => Navigator.of(ctx).pop(profile),
              ),
          ],
        ),
      ),
    );
    if (!mounted || selected == null) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _enhancing = true);
    final msg = await ref
        .read(liveSessionProvider.notifier)
        .reEnhanceSavedSession(widget.session, profile: selected);
    if (!mounted) return;
    setState(() => _enhancing = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final session = widget.session;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsetsDirectional.all(22),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.title,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${session.turns.length} turns · ${session.speakerCount} speakers',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (session.isEnhanced) const _EnhancedBadge(),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Rename session',
                  onPressed: widget.onRename,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (session.savedFolderPath != null)
                  FilledButton.icon(
                    onPressed: _enhancing
                        ? null
                        : () => unawaited(_showEnhanceSheet()),
                    style: FilledButton.styleFrom(
                      backgroundColor: washi.vermilion,
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(
                      _enhancing
                          ? Icons.hourglass_top_rounded
                          : Icons.auto_fix_high_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _enhancing ? 'Enhancing...' : 'Enhance Audio',
                    ),
                  ),
                FilledButton.tonalIcon(
                  onPressed: () {
                    unawaited(
                      widget.onCopy(
                        'Bilingual (JP+EN)',
                        TranscriptFormatter.toBilingualText(
                          session.title,
                          session.turns,
                          summary: session.summary,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy Bilingual'),
                ),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      widget.onCopy(
                        'English Text',
                        TranscriptFormatter.toEnglishText(session.turns),
                      ),
                    );
                  },
                  child: const Text('EN'),
                ),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      widget.onCopy(
                        'Original Text',
                        TranscriptFormatter.toJapaneseText(session.turns),
                      ),
                    );
                  },
                  child: const Text('Original'),
                ),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      widget.onCopy(
                        'English SRT',
                        TranscriptFormatter.toSrt(
                          session.turns,
                          japanese: false,
                        ),
                      ),
                    );
                  },
                  child: const Text('SRT'),
                ),
                FilterChip(
                  label: const Text('Original text'),
                  selected: _showOriginal,
                  onSelected: (v) => setState(() => _showOriginal = v),
                ),
              ],
            ),
            if (session.summary.trim().isNotEmpty) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 16,
                            color: washi.vermilion,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'AI SUMMARY',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: washi.vermilion,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Copy summary',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              unawaited(
                                widget.onCopy('Summary', session.summary),
                              );
                            },
                            icon: Icon(
                              Icons.copy_rounded,
                              size: 16,
                              color: washi.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        session.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: washi.inkPrimary,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Divider(color: washi.hairline),
            for (var i = 0; i < session.turns.length; i++) ...[
              SpeakerTurnRow(
                turn: session.turns[i],
                showJapanese: _showOriginal,
                hapticsEnabled: widget.hapticsEnabled,
              ),
              if (i < session.turns.length - 1) Divider(color: washi.hairline),
            ],
          ],
        ),
      ),
    );
  }
}
