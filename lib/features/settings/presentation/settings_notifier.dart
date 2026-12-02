import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/features/live_session/data/gemini_translator_service.dart';
import 'package:koto_live/features/settings/data/settings_repository.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';

/// Immutable UI state for Settings screen including live connection test feedback.
@immutable
class SettingsState {
  const SettingsState({
    required this.settings,
    this.isTestingKey = false,
    this.testFeedback,
    this.testSucceeded,
  });

  final AppSettings settings;
  final bool isTestingKey;
  final String? testFeedback;
  final bool? testSucceeded;

  SettingsState copyWith({
    AppSettings? settings,
    bool? isTestingKey,
    String? testFeedback,
    bool? testSucceeded,
    bool clearFeedback = false,
  }) {
    return SettingsState(
      settings: settings ?? this.settings,
      isTestingKey: isTestingKey ?? this.isTestingKey,
      testFeedback: clearFeedback ? null : (testFeedback ?? this.testFeedback),
      testSucceeded: clearFeedback
          ? null
          : (testSucceeded ?? this.testSucceeded),
    );
  }
}

/// Single ViewModel for [AppSettings] persistence and API key verification.
class SettingsNotifier extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final loaded = ref.watch(settingsRepositoryProvider).load();
    return SettingsState(settings: loaded);
  }

  Future<void> updateSettings(AppSettings updated) async {
    state = state.copyWith(settings: updated, clearFeedback: true);
    await ref.read(settingsRepositoryProvider).save(updated);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await updateSettings(state.settings.copyWith(themeMode: mode));
  }

  Future<void> toggleShowJapanese() async {
    await updateSettings(
      state.settings.copyWith(showJapanese: !state.settings.showJapanese),
    );
  }

  Future<void> setLanguages({
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    await updateSettings(
      state.settings.copyWith(
        sourceLanguage: sourceLanguage,
        targetLanguage: targetLanguage,
      ),
    );
  }

  Future<void> swapLanguages() async {
    final current = state.settings;
    if (!current.canSwapLanguages) return;
    await updateSettings(
      current.copyWith(
        sourceLanguage: current.targetLanguage,
        targetLanguage: current.sourceLanguage,
      ),
    );
  }

  Future<void> setHapticsEnabled({required bool enabled}) async {
    await updateSettings(state.settings.copyWith(hapticsEnabled: enabled));
  }

  Future<void> testApiKey(AppSettings candidate) async {
    state = state.copyWith(
      settings: candidate,
      isTestingKey: true,
      clearFeedback: true,
    );
    await ref.read(settingsRepositoryProvider).save(candidate);

    final result = await ref
        .read(translatorServiceProvider)
        .testConnection(candidate);
    if (!ref.mounted) return;
    switch (result) {
      case Ok(:final value):
        state = state.copyWith(
          isTestingKey: false,
          testSucceeded: true,
          testFeedback: value,
        );
      case Err(:final failure):
        state = state.copyWith(
          isTestingKey: false,
          testSucceeded: false,
          testFeedback: failure.message,
        );
    }
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);
