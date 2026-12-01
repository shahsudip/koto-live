import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/app_version.dart';
import 'package:koto_live/core/services/app_update_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/settings/domain/api_key_inspector.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Editorial Settings screen with instant API key inspection, auto-provider detection, and Washi theme controls.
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
    await ref.read(settingsProvider.notifier).updateSettings(_draftSettings());
    if (!mounted) return;
    messenger.showSnackBar(const SnackBar(content: Text('Settings saved.')));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(settingsProvider);
    final washi = context.washi;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: washi.hairline),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsetsDirectional.all(24),
            children: [
              Text('Translation Engine', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                '100+ hours of live meetings & ~800k+ translated words per 10 USD in API credits - works identically on Desktop, Web, and Mobile.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: _obscureKey,
                onChanged: _onKeyChanged,
                decoration: InputDecoration(
                  labelText: 'API Key (AIza... for AI Studio, or AQ... for Vertex AI)',
                  suffixIcon: IconButton(
                    tooltip: _obscureKey ? 'Show key' : 'Hide key',
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    icon: Icon(
                      _obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _ApiKeyDiagnosisCard(inspection: _inspection),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Use Vertex AI (Google Cloud Credits)'),
                subtitle: const Text(
                  'Auto-selected when you paste an AQ... key; turned off automatically for AIza... keys.',
                ),
                value: _useVertexAi,
                onChanged: (v) => setState(() => _useVertexAi = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _model,
                decoration: const InputDecoration(labelText: 'Model'),
                items: AppSettings.supportedModels
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(growable: false),
                onChanged: (val) {
                  if (val != null) setState(() => _model = val);
                },
              ),
              const SizedBox(height: 16),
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
                    onPressed: (state.isTestingKey || !_inspection.canAttemptCall)
                        ? null
                        : () {
                            unawaited(
                              ref.read(settingsProvider.notifier).testApiKey(_draftSettings()),
                            );
                          },
                    icon: state.isTestingKey
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.bolt_rounded, size: 18),
                    label: Text(state.isTestingKey ? 'Testing...' : 'Test Connection'),
                  ),
                ],
              ),
              if (state.testFeedback != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsetsDirectional.all(14),
                  decoration: BoxDecoration(
                    color: (state.testSucceeded ?? false)
                        ? washi.paperElevated
                        : washi.vermilionSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (state.testSucceeded ?? false)
                          ? washi.speakerInks[1]
                          : washi.vermilion,
                    ),
                  ),
                  child: Text(
                    state.testFeedback!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: washi.inkPrimary,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Divider(color: washi.hairline),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('High-Accuracy 2-Step Engine & Studio Enhancement'),
                subtitle: const Text(
                  'Uses dedicated gemini-3.5-transcribe (better Japanese & dialects) + contextual translation + full-audio post-stop enhancement.',
                ),
                value: state.settings.highAccuracyMode,
                onChanged: (v) {
                  unawaited(
                    ref.read(settingsProvider.notifier).updateSettings(
                          state.settings.copyWith(highAccuracyMode: v),
                        ),
                  );
                },
              ),
              const SizedBox(height: 16),
              Divider(color: washi.hairline),
              const SizedBox(height: 20),
              Text('Domain Glossary (Optional)', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'One entry per line (Original = Translation). Useful for technical terms or movie/anime names.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _glossaryCtrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'kiban = PCB / circuit board\nrimokon = remote controller',
                ),
              ),
              const SizedBox(height: 28),
              Divider(color: washi.hairline),
              const SizedBox(height: 20),
              Text('Washi Paper Theme', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Washi Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Sumi Dark')),
                ],
                selected: {state.settings.themeMode},
                onSelectionChanged: (selection) {
                  unawaited(
                    ref.read(settingsProvider.notifier).setThemeMode(selection.first),
                  );
                },
              ),
              const SizedBox(height: 28),
              Divider(color: washi.hairline),
              const SizedBox(height: 20),
              const _AboutAndUpdatesSection(),
              const SizedBox(height: 24),
            ],
          ),
        ),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('App Version & Updates', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Current version: v${AppVersion.current}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: update.isChecking || update.isDownloading
                  ? null
                  : () {
                      unawaited(ref.read(appUpdateProvider.notifier).checkForUpdates());
                    },
              icon: update.isChecking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.system_update_alt_rounded, size: 18),
              label: Text(update.isChecking ? 'Checking...' : 'Check for Updates'),
            ),
          ],
        ),
        if (update.statusMessage != null) ...[
          const SizedBox(height: 10),
          Text(
            update.statusMessage!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: newer != null ? washi.vermilion : washi.inkSecondary,
                  fontWeight: newer != null ? FontWeight.w600 : FontWeight.w400,
                ),
          ),
        ],
        if (newer != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsetsDirectional.all(16),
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
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: washi.inkPrimary,
                      ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  newer.whatsNew,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: washi.inkPrimary,
                      ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: update.isDownloading
                      ? null
                      : () {
                          unawaited(
                            ref.read(appUpdateProvider.notifier).installAvailableUpdate(),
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
        ],
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "WHAT'S NEW IN v${AppVersion.current}",
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: washi.vermilion,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppVersion.whatsNewCurrent,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: washi.inkPrimary,
                      ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ApiKeyDiagnosisCard extends StatelessWidget {
  const _ApiKeyDiagnosisCard({required this.inspection});

  final ApiKeyInspection inspection;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final (accent, bg, icon) = switch (inspection.severity) {
      ApiKeySeverity.ready => (
          washi.speakerInks[1],
          washi.paperElevated,
          Icons.check_circle_outline_rounded,
        ),
      ApiKeySeverity.info => (
          washi.speakerInks[0],
          washi.paperElevated,
          Icons.info_outline_rounded,
        ),
      ApiKeySeverity.warning => (
          washi.speakerInks[2],
          washi.paperElevated,
          Icons.warning_amber_rounded,
        ),
      ApiKeySeverity.blocked => (
          washi.vermilion,
          washi.vermilionSoft,
          Icons.error_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${inspection.providerLabel} - ${inspection.headline}',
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
            const SizedBox(height: 4),
            Text(
              'Tip: Extra prefix, quotes, or spaces will be cleaned automatically when you save.',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: accent),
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
