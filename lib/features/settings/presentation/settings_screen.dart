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

/// Editorial Settings screen with grouped cards, language controls, live API key diagnostics,
/// Washi theme selector, haptic feedback toggle, and version updates.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _glossaryCtrl;
  late bool _useVertexAi;
  late String _model;
  late ApiKeyInspection _inspection;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    final current = ref.read(settingsProvider).settings;
    _apiKeyCtrl = TextEditingController(text: current.apiKey);
    _glossaryCtrl = TextEditingController(text: current.glossary);
    _useVertexAi = current.useVertexAi;
    _model = AppSettings.supportedModels.contains(current.model)
        ? current.model
        : AppSettings.supportedModels.first;
    _inspection = ApiKeyInspector.inspect(current.apiKey);
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _glossaryCtrl.dispose();
    super.dispose();
  }

  void _onKeyChanged(String value) {
    final inspected = ApiKeyInspector.inspect(value);
    setState(() {
      _inspection = inspected;
      if (inspected.suggestedUseVertexAi != null) {
        _useVertexAi = inspected.suggestedUseVertexAi!;
      }
    });
  }

  Future<void> _pasteApiKey() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text?.trim();
    if (!mounted || pasted == null || pasted.isEmpty) return;
    _apiKeyCtrl.text = pasted;
    _onKeyChanged(pasted);
  }

  AppSettings _draftSettings() {
    final inspected = ApiKeyInspector.inspect(_apiKeyCtrl.text);
    if (inspected.wasCleaned && inspected.cleanedKey != _apiKeyCtrl.text) {
      _apiKeyCtrl.text = inspected.cleanedKey;
    }
    final current = ref.read(settingsProvider).settings;
    return current.copyWith(
      apiKey: inspected.cleanedKey,
      useVertexAi: inspected.suggestedUseVertexAi ?? _useVertexAi,
      model: _model,
      glossary: _glossaryCtrl.text,
    );
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final hapticsEnabled = ref.read(settingsProvider).settings.hapticsEnabled;
    context.washiHaptics.fire(
      context.washiHaptics.success,
      enabled: hapticsEnabled,
    );
    await ref.read(settingsProvider.notifier).updateSettings(_draftSettings());
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Settings saved.')));
  }

  int get _glossaryTermCount => _glossaryCtrl.text
      .split('\n')
      .where((line) => line.trim().isNotEmpty)
      .length;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(settingsProvider);
    final settings = state.settings;
    final washi = context.washi;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: TextButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Save'),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: washi.hairline),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 20, 20, 36),
            children: [
              // 1. Languages Section
              _SettingsSectionCard(
                icon: Icons.translate_rounded,
                title: 'Languages',
                subtitle: 'Choose spoken input and live translation output.',
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: settings.sourceLanguage,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Source',
                              isDense: true,
                            ),
                            items: AppSettings.sourceLanguages
                                .map(
                                  (lang) => DropdownMenuItem(
                                    value: lang,
                                    child: Text(
                                      lang,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (val) {
                              if (val == null) return;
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
                                  context.washiHaptics.fire(
                                    context.washiHaptics.select,
                                    enabled: settings.hapticsEnabled,
                                  );
                                  unawaited(
                                    ref
                                        .read(settingsProvider.notifier)
                                        .swapLanguages(),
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
                              labelText: 'Target',
                              isDense: true,
                            ),
                            items: AppSettings.targetLanguages
                                .map(
                                  (lang) => DropdownMenuItem(
                                    value: lang,
                                    child: Text(
                                      lang,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (val) {
                              if (val == null) return;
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
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Show Original Transcript'),
                      subtitle: const Text(
                        'Display the original spoken script beneath each translation.',
                      ),
                      value: settings.showJapanese,
                      onChanged: (_) {
                        unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .toggleShowJapanese(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Translation Engine Section
              _SettingsSectionCard(
                icon: Icons.bolt_rounded,
                title: 'Translation Engine',
                subtitle:
                    r'100+ hours of live meetings & ~800k+ words per $10 in API credits -- identical across Mobile, Desktop, and Web.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _apiKeyCtrl,
                      obscureText: _obscureKey,
                      onChanged: _onKeyChanged,
                      decoration: InputDecoration(
                        labelText:
                            'API Key (AIza... for AI Studio, AQ... for Vertex AI)',
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Paste key from clipboard',
                              onPressed: () => unawaited(_pasteApiKey()),
                              icon: const Icon(
                                Icons.content_paste_rounded,
                                size: 19,
                              ),
                            ),
                            IconButton(
                              tooltip: _obscureKey ? 'Show key' : 'Hide key',
                              onPressed: () =>
                                  setState(() => _obscureKey = !_obscureKey),
                              icon: Icon(
                                _obscureKey
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ApiKeyDiagnosisCard(inspection: _inspection),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Use Vertex AI (Google Cloud Credits)'),
                      subtitle: const Text(
                        'Auto-selected for AQ... keys; turned off automatically for AIza... keys.',
                      ),
                      value: _useVertexAi,
                      onChanged: (v) => setState(() => _useVertexAi = v),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _model,
                      decoration: const InputDecoration(labelText: 'Model'),
                      items: AppSettings.supportedModels
                          .map(
                            (m) => DropdownMenuItem(value: m, child: Text(m)),
                          )
                          .toList(growable: false),
                      onChanged: (val) {
                        if (val != null) setState(() => _model = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Save Settings'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              (state.isTestingKey ||
                                  !_inspection.canAttemptCall)
                              ? null
                              : () {
                                  unawaited(
                                    ref
                                        .read(settingsProvider.notifier)
                                        .testApiKey(_draftSettings()),
                                  );
                                },
                          icon: state.isTestingKey
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.bolt_rounded, size: 18),
                          label: Text(
                            state.isTestingKey
                                ? 'Testing...'
                                : 'Test Connection',
                          ),
                        ),
                      ],
                    ),
                    if (state.testFeedback != null) ...[
                      const SizedBox(height: 12),
                      _TestResultBanner(
                        succeeded: state.testSucceeded ?? false,
                        feedback: state.testFeedback!,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Divider(color: washi.hairline),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'High-Accuracy 2-Step Engine & Studio Enhancement',
                      ),
                      subtitle: const Text(
                        'Dedicated gemini-3.5-transcribe ASR + contextual translation + post-stop full-audio upgrade.',
                      ),
                      value: settings.highAccuracyMode,
                      onChanged: (v) {
                        unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .updateSettings(
                                settings.copyWith(highAccuracyMode: v),
                              ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Domain Glossary Section
              _SettingsSectionCard(
                icon: Icons.menu_book_outlined,
                title: 'Domain Glossary (Optional)',
                subtitle:
                    'One entry per line (Original = Translation) for engineering terms, product names, or character names.',
                trailing: _glossaryTermCount > 0
                    ? Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: washi.paperSubtle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$_glossaryTermCount term${_glossaryTermCount == 1 ? '' : 's'}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: washi.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      )
                    : null,
                child: TextField(
                  controller: _glossaryCtrl,
                  maxLines: 5,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText:
                        'kiban = PCB / circuit board\nrimokon = remote controller',
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4. Appearance & Feedback Section
              _SettingsSectionCard(
                icon: Icons.palette_outlined,
                title: 'Appearance & Feedback',
                subtitle: 'Switch between warm Washi Paper and Sumi Dark ink.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(
                              Icons.brightness_auto_outlined,
                              size: 16,
                            ),
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.wb_sunny_outlined, size: 16),
                            label: Text('Washi Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined, size: 16),
                            label: Text('Sumi Dark'),
                          ),
                        ],
                        selected: {settings.themeMode},
                        onSelectionChanged: (selection) {
                          context.washiHaptics.fire(
                            context.washiHaptics.select,
                            enabled: settings.hapticsEnabled,
                          );
                          unawaited(
                            ref
                                .read(settingsProvider.notifier)
                                .setThemeMode(selection.first),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Haptic Feedback'),
                      subtitle: const Text(
                        'Subtle tactile confirmation when starting, stopping, or copying transcripts.',
                      ),
                      value: settings.hapticsEnabled,
                      onChanged: (enabled) {
                        unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setHapticsEnabled(enabled: enabled),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4.5 Mobile Permissions Section
              Consumer(
                builder: (context, ref, _) {
                  final perm = ref.watch(appPermissionProvider);
                  if (!perm.isMobileRuntime) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 16),
                    child: _SettingsSectionCard(
                      icon: Icons.verified_user_outlined,
                      title: 'App Permissions',
                      subtitle:
                          'Microphone is required for live translation. Storage saves .wav recordings and exports.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Microphone: ${perm.microphoneGranted ? "Allowed" : "Not Allowed"}',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Storage: ${perm.storageGranted ? "Allowed" : "Not Allowed"}',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () {
                                  unawaited(
                                    ref
                                        .read(appPermissionProvider.notifier)
                                        .requestAll(),
                                  );
                                },
                                icon: const Icon(Icons.mic_rounded, size: 18),
                                label: const Text('Grant Permissions'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  unawaited(
                                    ref
                                        .read(appPermissionProvider.notifier)
                                        .openSystemSettings(),
                                  );
                                },
                                icon: const Icon(
                                  Icons.settings_outlined,
                                  size: 18,
                                ),
                                label: const Text('Open App Settings'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              // 5. About & Updates Section
              const _AboutAndUpdatesSection(),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: washi.vermilionSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 17, color: washi.vermilion),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 6),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _TestResultBanner extends StatelessWidget {
  const _TestResultBanner({required this.succeeded, required this.feedback});

  final bool succeeded;
  final String feedback;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final accent = succeeded ? washi.success : washi.vermilion;
    final bg = succeeded ? washi.successSoft : washi.vermilionSoft;
    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            succeeded
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            size: 18,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              feedback,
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

class _AboutAndUpdatesSection extends ConsumerWidget {
  const _AboutAndUpdatesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdateProvider);
    final washi = context.washi;
    final newer = update.availableUpdate;
    final bullets = AppVersion.whatsNewCurrent
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'^-\s*'), '').trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    return _SettingsSectionCard(
      icon: Icons.system_update_alt_rounded,
      title: 'App Version & Updates',
      subtitle: 'Current installed version: v${AppVersion.current}',
      trailing: OutlinedButton.icon(
        onPressed: update.isChecking || update.isDownloading
            ? null
            : () {
                unawaited(
                  ref.read(appUpdateProvider.notifier).checkForUpdates(),
                );
              },
        icon: update.isChecking
            ? const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded, size: 17),
        label: Text(update.isChecking ? 'Checking...' : 'Check'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (update.statusMessage != null) ...[
            Text(
              update.statusMessage!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: newer != null ? washi.vermilion : washi.inkSecondary,
                fontWeight: newer != null ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (newer != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.all(14),
              decoration: BoxDecoration(
                color: washi.vermilionSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: washi.vermilion),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "What's New in ${newer.version}",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    newer.whatsNew,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: washi.inkPrimary),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: update.isDownloading
                        ? null
                        : () {
                            unawaited(
                              ref
                                  .read(appUpdateProvider.notifier)
                                  .installAvailableUpdate(),
                            );
                          },
                    icon: update.isDownloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      update.isDownloading
                          ? 'Downloading Installer...'
                          : 'Update Now (${newer.version})',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsetsDirectional.all(14),
            decoration: BoxDecoration(
              color: washi.paper,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: washi.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "WHAT'S NEW IN v${AppVersion.current}",
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: washi.vermilion,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 10),
                for (final item in bullets)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(top: 7),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: washi.vermilion,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: washi.inkPrimary,
                                  fontSize: 13.5,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApiKeyDiagnosisCard extends StatelessWidget {
  const _ApiKeyDiagnosisCard({required this.inspection});

  final ApiKeyInspection inspection;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final (accent, bg, icon, badge) = switch (inspection.severity) {
      ApiKeySeverity.ready => (
        washi.success,
        washi.successSoft,
        Icons.check_circle_outline_rounded,
        'READY',
      ),
      ApiKeySeverity.info => (
        washi.speakerInks[0],
        washi.paper,
        Icons.info_outline_rounded,
        'INFO',
      ),
      ApiKeySeverity.warning => (
        washi.warning,
        washi.warningSoft,
        Icons.warning_amber_rounded,
        'CHECK',
      ),
      ApiKeySeverity.blocked => (
        washi.vermilion,
        washi.vermilionSoft,
        Icons.error_outline_rounded,
        'UNSUPPORTED',
      ),
    };

    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${inspection.providerLabel} ? ${inspection.headline}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: washi.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            inspection.guidance,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: washi.inkSecondary,
              fontSize: 13,
            ),
          ),
          if (inspection.wasCleaned) ...[
            const SizedBox(height: 6),
            Text(
              'Tip: Extra prefix, quotes, or spaces will be cleaned automatically when you save.',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: accent),
            ),
          ],
          if (inspection.steps.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (var i = 0; i < inspection.steps.length; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 3),
                child: Text(
                  '${i + 1}. ${inspection.steps[i]}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: washi.inkPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
