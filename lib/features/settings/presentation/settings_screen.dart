import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/app_version.dart';
import 'package:koto_live/core/services/app_permission_service.dart';
import 'package:koto_live/core/services/app_update_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/settings/domain/api_key_inspector.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Compact native grouped Settings screen (iOS/Android style, zero long text walls).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(settingsProvider);
    final settings = state.settings;
    final perm = ref.watch(appPermissionProvider);
    final update = ref.watch(appUpdateProvider);
    final washi = context.washi;
    final notifier = ref.read(settingsProvider.notifier);

    final glossaryCount = settings.glossary
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .length;
    final activeModel = AppSettings.supportedModels.contains(settings.model)
        ? settings.model
        : AppSettings.supportedModels.first;

    return Scaffold(
      backgroundColor: washi.paper,
      appBar: AppBar(title: const Text('Settings'), centerTitle: false),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 28),
            children: [
              const _SectionLabel('Translation Engine'),
              _GroupedCard(
                children: [
                  _NavRow(
                    icon: Icons.key_rounded,
                    title: 'API Key',
                    subtitle: settings.hasApiKey
                        ? '${settings.maskedApiKey} (${settings.useVertexAi ? "Vertex AI" : "AI Studio"})'
                        : 'Not configured',
                    trailingBadge: settings.hasApiKey ? 'Ready' : 'Required',
                    badgePositive: settings.hasApiKey,
                    onTap: () => unawaited(_showApiKeyDialog(context, ref)),
                  ),
                  _Hairline(),
                  _NavRow(
                    icon: Icons.memory_rounded,
                    title: 'Model',
                    subtitle: activeModel,
                    onTap: () =>
                        unawaited(_showModelPicker(context, ref, activeModel)),
                  ),
                  _Hairline(),
                  _NavRow(
                    icon: Icons.translate_rounded,
                    title: 'Languages',
                    subtitle:
                        '${settings.sourceLanguage} -> ${settings.targetLanguage}',
                    onTap: () => unawaited(_showLanguageDialog(context, ref)),
                  ),
                  _Hairline(),
                  SwitchListTile(
                    secondary: Icon(
                      Icons.subtitles_outlined,
                      size: 20,
                      color: washi.inkSecondary,
                    ),
                    title: const Text('Show Original Script'),
                    value: settings.showJapanese,
                    onChanged: (_) => unawaited(notifier.toggleShowJapanese()),
                  ),
                  _Hairline(),
                  _NavRow(
                    icon: Icons.book_outlined,
                    title: 'Custom Glossary',
                    subtitle: glossaryCount == 0
                        ? 'None'
                        : '$glossaryCount ${glossaryCount == 1 ? "term" : "terms"}',
                    onTap: () => unawaited(_showGlossaryDialog(context, ref)),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const _SectionLabel('App & Device'),
              _GroupedCard(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      12,
                      16,
                      12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.contrast_rounded,
                          size: 20,
                          color: washi.inkSecondary,
                        ),
                        const SizedBox(width: 14),
                        Text(
                          'Theme',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const Spacer(),
                        SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          style: ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            padding: WidgetStateProperty.all(
                              const EdgeInsets.symmetric(horizontal: 10),
                            ),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('Auto'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('Dark'),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (sel) {
                            unawaited(notifier.setThemeMode(sel.first));
                          },
                        ),
                      ],
                    ),
                  ),
                  _Hairline(),
                  SwitchListTile(
                    secondary: Icon(
                      Icons.vibration_rounded,
                      size: 20,
                      color: washi.inkSecondary,
                    ),
                    title: const Text('Haptic Feedback'),
                    value: settings.hapticsEnabled,
                    onChanged: (val) =>
                        unawaited(notifier.setHapticsEnabled(enabled: val)),
                  ),
                  if (perm.isMobileRuntime) ...[
                    _Hairline(),
                    _NavRow(
                      icon: Icons.verified_user_outlined,
                      title: 'Permissions',
                      subtitle:
                          'Mic: ${perm.microphoneGranted ? "Allowed" : "Denied"} ? Storage: ${perm.storageGranted ? "Allowed" : "Denied"}',
                      trailingBadge: perm.allRequiredGranted ? 'OK' : 'Fix',
                      badgePositive: perm.allRequiredGranted,
                      onTap: () {
                        if (perm.permanentlyDenied) {
                          unawaited(
                            ref
                                .read(appPermissionProvider.notifier)
                                .openSystemSettings(),
                          );
                        } else {
                          unawaited(
                            ref
                                .read(appPermissionProvider.notifier)
                                .requestAll(),
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              const _SectionLabel('About'),
              _GroupedCard(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: washi.inkSecondary,
                    ),
                    title: const Text('Koto Live v${AppVersion.current}'),
                    subtitle: update.availableUpdate != null
                        ? Text(
                            'Update ${update.availableUpdate!.version} ready',
                            style: TextStyle(color: washi.vermilion),
                          )
                        : null,
                    trailing: update.availableUpdate != null
                        ? FilledButton(
                            onPressed: update.isDownloading
                                ? null
                                : () => unawaited(
                                    ref
                                        .read(appUpdateProvider.notifier)
                                        .installAvailableUpdate(),
                                  ),
                            child: Text(
                              update.isDownloading ? 'Updating...' : 'Update',
                            ),
                          )
                        : TextButton(
                            onPressed: update.isChecking
                                ? null
                                : () => unawaited(
                                    ref
                                        .read(appUpdateProvider.notifier)
                                        .checkForUpdates(),
                                  ),
                            child: Text(
                              update.isChecking ? 'Checking...' : 'Check',
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showApiKeyDialog(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).settings;
    final ctrl = TextEditingController(text: current.apiKey);
    var obscure = true;
    var useVertex = current.useVertexAi;
    var inspection = ApiKeyInspector.inspect(current.apiKey);
    String? testMsg;
    var testing = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.washi.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final washi = ctx.washi;
          final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;

          void onChanged(String raw) {
            final next = ApiKeyInspector.inspect(raw);
            setModalState(() {
              inspection = next;
              if (next.suggestedUseVertexAi != null) {
                useVertex = next.suggestedUseVertexAi!;
              }
            });
          }

          return Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              20,
              16,
              20,
              20 + bottomInset,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'API Key',
                  style: Theme.of(
                    ctx,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  obscureText: obscure,
                  onChanged: onChanged,
                  decoration: InputDecoration(
                    labelText: 'Vertex AI (AQ...) or Gemini (AIza...) Key',
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Paste',
                          icon: const Icon(Icons.content_paste_rounded),
                          onPressed: () async {
                            final data = await Clipboard.getData(
                              Clipboard.kTextPlain,
                            );
                            final text = data?.text?.trim();
                            if (text == null || text.isEmpty) return;
                            ctrl.text = text;
                            onChanged(text);
                          },
                        ),
                        IconButton(
                          tooltip: obscure ? 'Show' : 'Hide',
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setModalState(() => obscure = !obscure),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  inspection.headline,
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: inspection.severity == ApiKeySeverity.blocked
                        ? washi.vermilion
                        : washi.inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (testMsg != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    testMsg!,
                    style: Theme.of(
                      ctx,
                    ).textTheme.bodySmall?.copyWith(color: washi.success),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: testing
                          ? null
                          : () async {
                              setModalState(() {
                                testing = true;
                                testMsg = 'Testing connection...';
                              });
                              final candidate = current.copyWith(
                                apiKey: inspection.cleanedKey,
                                useVertexAi:
                                    inspection.suggestedUseVertexAi ??
                                    useVertex,
                              );
                              await ref
                                  .read(settingsProvider.notifier)
                                  .testApiKey(candidate);
                              final res = ref.read(settingsProvider);
                              setModalState(() {
                                testing = false;
                                testMsg = res.testFeedback ?? 'Done.';
                              });
                            },
                      child: const Text('Test'),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        final updated = current.copyWith(
                          apiKey: inspection.cleanedKey,
                          useVertexAi:
                              inspection.suggestedUseVertexAi ?? useVertex,
                        );
                        await ref
                            .read(settingsProvider.notifier)
                            .updateSettings(updated);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showModelPicker(
    BuildContext context,
    WidgetRef ref,
    String currentModel,
  ) async {
    final current = ref.read(settingsProvider).settings;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: context.washi.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'Translation Model',
                style: Theme.of(
                  ctx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          for (final model in AppSettings.supportedModels)
            ListTile(
              title: Text(model),
              trailing: model == currentModel
                  ? Icon(Icons.check_rounded, color: ctx.washi.vermilion)
                  : null,
              onTap: () async {
                await ref
                    .read(settingsProvider.notifier)
                    .updateSettings(current.copyWith(model: model));
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Future<void> _showLanguageDialog(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).settings;
    var src = current.sourceLanguage;
    var tgt = current.targetLanguage;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: context.washi.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Languages',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: src,
                decoration: const InputDecoration(labelText: 'Spoken Audio'),
                items: AppSettings.sourceLanguages
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(growable: false),
                onChanged: (v) {
                  if (v != null) setModalState(() => src = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: tgt,
                decoration: const InputDecoration(labelText: 'Translate To'),
                items: AppSettings.targetLanguages
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(growable: false),
                onChanged: (v) {
                  if (v != null) setModalState(() => tgt = v);
                },
              ),
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  onPressed: () async {
                    await ref
                        .read(settingsProvider.notifier)
                        .setLanguages(sourceLanguage: src, targetLanguage: tgt);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showGlossaryDialog(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).settings;
    final ctrl = TextEditingController(text: current.glossary);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.washi.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(20, 16, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Custom Glossary',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'One term per line (e.g. RJ705 = slope mower)',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      await ref
                          .read(settingsProvider.notifier)
                          .updateSettings(
                            current.copyWith(glossary: ctrl.text),
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    ctrl.dispose();
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: context.washi.inkSecondary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Material(
      color: washi.paperElevated,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: washi.hairline),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _Hairline extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(height: 1, indent: 52, color: context.washi.hairline);
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingBadge,
    this.badgePositive = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingBadge;
  final bool badgePositive;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return ListTile(
      leading: Icon(icon, size: 20, color: washi.inkSecondary),
      title: Text(title),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: washi.inkSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingBadge != null) ...[
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: badgePositive ? washi.successSoft : washi.vermilionSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                trailingBadge!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: badgePositive ? washi.success : washi.vermilion,
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: washi.inkSecondary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
