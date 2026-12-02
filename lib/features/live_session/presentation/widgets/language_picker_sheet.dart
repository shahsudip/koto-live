import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/layout/window_size_class.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Opens an adaptive modal sheet (compact) or dialog (medium+) to choose or swap languages.
Future<void> showLanguagePickerSheet(BuildContext context) {
  final isCompact = windowSizeClassOf(context).isCompact;
  if (isCompact) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _LanguagePickerBody(),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => const Dialog(
      insetPadding: EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(width: 460, child: _LanguagePickerBody()),
    ),
  );
}

class _LanguagePickerBody extends ConsumerWidget {
  const _LanguagePickerBody();

  static const _presets = [
    ('Japanese', 'English', 'JP → EN'),
    ('Auto-Detect', 'English', 'Auto → EN'),
    ('English', 'Japanese', 'EN → JP'),
    ('Japanese', 'Nepali', 'JP → NE'),
    ('Japanese', 'Hindi', 'JP → HI'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider.select((s) => s.settings));
    final washi = context.washi;
    final haptics = context.washiHaptics;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.translate_rounded, size: 20, color: washi.vermilion),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Translation Languages',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Choose the spoken language and the live translation output.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (src, dst, label) in _presets)
                ChoiceChip(
                  label: Text(label),
                  selected:
                      settings.sourceLanguage == src &&
                      settings.targetLanguage == dst,
                  onSelected: (_) {
                    haptics.fire(
                      haptics.select,
                      enabled: settings.hapticsEnabled,
                    );
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setLanguages(
                            sourceLanguage: src,
                            targetLanguage: dst,
                          ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: settings.sourceLanguage,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Spoken (Source)',
                    isDense: true,
                  ),
                  items: AppSettings.sourceLanguages
                      .map(
                        (lang) => DropdownMenuItem<String>(
                          value: lang,
                          child: Text(lang, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (val) {
                    if (val == null) return;
                    haptics.fire(
                      haptics.select,
                      enabled: settings.hapticsEnabled,
                    );
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setLanguages(
                            sourceLanguage: val,
                            targetLanguage: settings.targetLanguage,
                          ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Swap languages',
                onPressed: settings.canSwapLanguages
                    ? () {
                        haptics.fire(
                          haptics.commit,
                          enabled: settings.hapticsEnabled,
                        );
                        unawaited(
                          ref.read(settingsProvider.notifier).swapLanguages(),
                        );
                      }
                    : null,
                icon: const Icon(Icons.swap_horiz_rounded, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: settings.targetLanguage,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Translate To',
                    isDense: true,
                  ),
                  items: AppSettings.targetLanguages
                      .map(
                        (lang) => DropdownMenuItem<String>(
                          value: lang,
                          child: Text(lang, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (val) {
                    if (val == null) return;
                    haptics.fire(
                      haptics.select,
                      enabled: settings.hapticsEnabled,
                    );
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setLanguages(
                            sourceLanguage: settings.sourceLanguage,
                            targetLanguage: val,
                          ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}
