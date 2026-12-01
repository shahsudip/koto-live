import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';

/// Editorial Settings screen with masked API key protection, 15+ languages, glossary, and Washi theme.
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
  late String _sourceLanguage;
  late String _targetLanguage;
  bool _editingKey = false;

  @override
  void initState() {
    super.initState();
    final current = ref.read(settingsProvider).settings;
    _apiKeyCtrl = TextEditingController();
    _glossaryCtrl = TextEditingController(text: current.glossary);
    _useVertexAi = current.useVertexAi;
    _model = AppSettings.supportedModels.contains(current.model)
        ? current.model
        : AppSettings.supportedModels.first;
    _sourceLanguage = current.sourceLanguage;
    _targetLanguage = current.targetLanguage;
    _editingKey = !current.hasApiKey;
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _glossaryCtrl.dispose();
    super.dispose();
  }

  AppSettings _draftSettings() {
    final current = ref.read(settingsProvider).settings;
    final typedKey = _apiKeyCtrl.text.trim();
    final effectiveKey = _editingKey && typedKey.isNotEmpty
        ? typedKey
        : current.apiKey;
    return current.copyWith(
      apiKey: effectiveKey,
      useVertexAi: _useVertexAi,
      model: _model,
      sourceLanguage: _sourceLanguage,
      targetLanguage: _targetLanguage,
      glossary: _glossaryCtrl.text,
    );
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final draft = _draftSettings();
    await ref.read(settingsProvider.notifier).updateSettings(draft);
    if (!mounted) return;
    if (draft.hasApiKey) {
      _apiKeyCtrl.clear();
      setState(() => _editingKey = false);
    }
    messenger.showSnackBar(const SnackBar(content: Text('Settings saved.')));
  }

  Future<void> _clearKey() async {
    final current = ref.read(settingsProvider).settings;
    await ref.read(settingsProvider.notifier).updateSettings(
          current.copyWith(apiKey: ''),
        );
    if (!mounted) return;
    _apiKeyCtrl.clear();
    setState(() => _editingKey = true);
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
              Text('Languages', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _sourceLanguage,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Spoken Language'),
                      items: AppSettings.sourceLanguages
                          .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                          .toList(growable: false),
                      onChanged: (v) {
                        if (v != null) setState(() => _sourceLanguage = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _targetLanguage,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Translate To'),
                      items: AppSettings.targetLanguages
                          .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                          .toList(growable: false),
                      onChanged: (v) {
                        if (v != null) setState(() => _targetLanguage = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Divider(color: washi.hairline),
              const SizedBox(height: 20),
              Text('Translation Engine', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 14),
              if (state.settings.hasApiKey && !_editingKey)
                Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: washi.paperElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: washi.hairline),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 18, color: washi.speakerInks[1]),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'API Key saved (${state.settings.maskedApiKey}) — hidden for security',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: washi.inkPrimary,
                              ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _editingKey = true),
                        child: const Text('Replace Key'),
                      ),
                      TextButton(
                        onPressed: () => unawaited(_clearKey()),
                        child: const Text('Remove'),
                      ),
                    ],
                  ),
                )
              else
                TextField(
                  controller: _apiKeyCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Paste Your Own API Key (Vertex AI AQ... or Gemini AIza...)',
                    suffixIcon: state.settings.hasApiKey
                        ? IconButton(
                            tooltip: 'Cancel',
                            onPressed: () => setState(() {
                              _apiKeyCtrl.clear();
                              _editingKey = false;
                            }),
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Use Vertex AI (Google Cloud Credits)'),
                subtitle: const Text('Recommended for AQ... keys linked to Google Cloud billing.'),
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
                    onPressed: state.isTestingKey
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
                  padding: const EdgeInsetsDirectional.all(12),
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
              const SizedBox(height: 28),
              Divider(color: washi.hairline),
              const SizedBox(height: 20),
              Text('Domain Glossary (Optional)', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'One entry per line (Source = Target). Useful for technical terms or movie/anime names.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _glossaryCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: '基板 = PCB / circuit board\nリモコン = remote controller',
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
            ],
          ),
        ),
      ),
    );
  }
}
