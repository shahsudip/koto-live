import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/services/text_export_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/presentation/widgets/speaker_turn_row.dart';
import 'package:koto_live/features/sessions/domain/conversation_turn.dart';
import 'package:koto_live/features/sessions/domain/meeting_session.dart';
import 'package:koto_live/features/sessions/presentation/sessions_notifier.dart';

/// Responsive master-detail Archive screen for reviewing & exporting saved conversations.
class SessionsScreen extends ConsumerStatefulWidget {
  const SessionsScreen({super.key});

  @override
  ConsumerState<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends ConsumerState<SessionsScreen> {
  String? _selectedId;
  String _searchQuery = '';

  Future<void> _copyText(String label, String content) async {
    final messenger = ScaffoldMessenger.of(context);
    await TextExportService.copyToClipboard(content);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Copied $label to clipboard.')),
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
    final washi = context.washi;
    final wide = MediaQuery.sizeOf(context).width >= 840;

    MeetingSession? selected;
    if (sessions.isNotEmpty) {
      selected = sessions.firstWhere(
        (s) => s.id == _selectedId,
        orElse: () => sessions.first,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Sessions'),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(allSessions.isEmpty ? 1 : 58),
          child: Column(
            children: [
              if (allSessions.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 10),
                  child: TextField(
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      hintText:
                          'Search transcripts (Japanese, English, speakers, summary)...',
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
              Divider(height: 1, color: washi.hairline),
            ],
          ),
        ),
      ),
      body: sessions.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.book_outlined, size: 36, color: washi.inkMuted),
                    const SizedBox(height: 12),
                    Text(
                      'No archived transcripts yet',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Record a meeting, YouTube talk, or movie in Live Studio and tap Stop & Archive.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            )
          : wide
          ? Row(
              children: [
                SizedBox(
                  width: 310,
                  child: _SessionList(
                    sessions: sessions,
                    selectedId: selected?.id,
                    onSelect: (id) => setState(() => _selectedId = id),
                    onDelete: (id) {
                      unawaited(
                        ref.read(sessionsProvider.notifier).deleteSession(id),
                      );
                    },
                  ),
                ),
                VerticalDivider(width: 1, color: washi.hairline),
                Expanded(
                  child: selected == null
                      ? const SizedBox.shrink()
                      : _SessionDetail(session: selected, onCopy: _copyText),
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
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: Text(match.title)),
                        body: _SessionDetail(session: match, onCopy: _copyText),
                      ),
                    ),
                  ),
                );
              },
              onDelete: (id) {
                unawaited(
                  ref.read(sessionsProvider.notifier).deleteSession(id),
                );
              },
            ),
    );
  }
}

class _SessionList extends StatelessWidget {
  const _SessionList({
    required this.sessions,
    required this.selectedId,
    required this.onSelect,
    required this.onDelete,
  });

  final List<MeetingSession> sessions;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return ListView.separated(
      padding: const EdgeInsetsDirectional.all(12),
      itemCount: sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final s = sessions[index];
        final isSelected = s.id == selectedId;
        return Material(
          color: isSelected ? washi.vermilionSoft : washi.paperElevated,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onSelect(s.id),
            child: Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected ? washi.vermilion : washi.hairline,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.title,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${s.turns.length} turns  ?  ${s.speakerCount} speakers${s.isEnhanced ? '  ?  Enhanced' : ''}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete session',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: washi.inkMuted,
                    ),
                    onPressed: () => onDelete(s.id),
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

class _SessionDetail extends StatelessWidget {
  const _SessionDetail({required this.session, required this.onCopy});

  final MeetingSession session;
  final Future<void> Function(String label, String content) onCopy;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsetsDirectional.all(24),
          children: [
            Text(
              session.title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    unawaited(
                      onCopy(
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
                  label: const Text('Copy JP + EN'),
                ),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      onCopy(
                        'English Text',
                        TranscriptFormatter.toEnglishText(session.turns),
                      ),
                    );
                  },
                  child: const Text('Copy EN'),
                ),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      onCopy(
                        'Japanese Text',
                        TranscriptFormatter.toJapaneseText(session.turns),
                      ),
                    );
                  },
                  child: const Text('Copy JP'),
                ),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      onCopy(
                        'English SRT',
                        TranscriptFormatter.toSrt(
                          session.turns,
                          japanese: false,
                        ),
                      ),
                    );
                  },
                  child: const Text('Copy SRT'),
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
                      Text(
                        'SUMMARY',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: washi.vermilion,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        session.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: washi.inkPrimary,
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
              SpeakerTurnRow(turn: session.turns[i], showJapanese: true),
              if (i < session.turns.length - 1) Divider(color: washi.hairline),
            ],
          ],
        ),
      ),
    );
  }
}
