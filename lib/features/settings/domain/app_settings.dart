import 'package:flutter/material.dart';

/// Immutable application settings persisted across sessions.
@immutable
class AppSettings {
  const AppSettings({
    required this.apiKey,
    required this.useVertexAi,
    required this.model,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.glossary,
    required this.themeMode,
    required this.showJapanese,
    this.highAccuracyMode = true,
    this.hapticsEnabled = true,
  });

  factory AppSettings.defaults() => const AppSettings(
    apiKey: '',
    useVertexAi: true,
    model: 'gemini-3.5-flash-lite',
    sourceLanguage: 'Japanese',
    targetLanguage: 'English',
    glossary: '',
    themeMode: ThemeMode.system,
    showJapanese: true,
  );

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final themeName = json['themeMode'] as String? ?? 'system';
    final themeMode = switch (themeName) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final src = (json['sourceLanguage'] as String? ?? 'Japanese').trim();
    final dst = (json['targetLanguage'] as String? ?? 'English').trim();
    return AppSettings(
      apiKey: (json['apiKey'] as String? ?? '').trim(),
      useVertexAi: json['useVertexAi'] as bool? ?? true,
      model: (json['model'] as String? ?? 'gemini-3.5-flash-lite').trim(),
      sourceLanguage: sourceLanguages.contains(src) ? src : 'Japanese',
      targetLanguage: targetLanguages.contains(dst) ? dst : 'English',
      glossary: json['glossary'] as String? ?? '',
      themeMode: themeMode,
      showJapanese: json['showJapanese'] as bool? ?? true,
      highAccuracyMode: json['highAccuracyMode'] as bool? ?? true,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
    );
  }

  static const supportedModels = [
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-4-argon',
    'gemini-4-hydrogen',
  ];

  static const sourceLanguages = [
    'Auto-Detect',
    'Japanese',
    'English',
    'Hindi',
    'Nepali',
    'Chinese (Mandarin)',
    'Korean',
    'Spanish',
    'French',
    'German',
    'Vietnamese',
    'Thai',
    'Indonesian',
    'Portuguese',
    'Arabic',
    'Russian',
  ];

  static const targetLanguages = [
    'English',
    'Japanese',
    'Hindi',
    'Nepali',
    'Chinese (Mandarin)',
    'Korean',
    'Spanish',
    'French',
    'German',
    'Vietnamese',
    'Thai',
    'Indonesian',
    'Portuguese',
    'Arabic',
    'Russian',
  ];

  final String apiKey;
  final bool useVertexAi;
  final String model;
  final String sourceLanguage;
  final String targetLanguage;
  final String glossary;
  final ThemeMode themeMode;
  final bool showJapanese;
  final bool highAccuracyMode;
  final bool hapticsEnabled;

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  /// Whether source and target languages can be swapped (`Auto-Detect` cannot be a target).
  bool get canSwapLanguages =>
      sourceLanguage != 'Auto-Detect' &&
      targetLanguages.contains(sourceLanguage) &&
      sourceLanguages.contains(targetLanguage);

  /// Safe masked label (e.g. `••••••••••••5cXQ`) so the full key is never exposed on screen.
  String get maskedApiKey {
    final k = apiKey.trim();
    if (k.isEmpty) return '';
    if (k.length <= 6) return '••••••';
    return '••••••••••••${k.substring(k.length - 4)}';
  }

  /// Short compact label for tight mobile header pills (e.g. `JP → EN`).
  String get compactLanguagePair =>
      '${_shortCode(sourceLanguage)} → ${_shortCode(targetLanguage)}';

  static String _shortCode(String lang) => switch (lang) {
    'Auto-Detect' => 'Auto',
    'Japanese' => 'JP',
    'English' => 'EN',
    'Hindi' => 'HI',
    'Nepali' => 'NE',
    'Chinese (Mandarin)' => 'ZH',
    'Korean' => 'KO',
    'Spanish' => 'ES',
    'French' => 'FR',
    'German' => 'DE',
    'Vietnamese' => 'VI',
    'Thai' => 'TH',
    'Indonesian' => 'ID',
    'Portuguese' => 'PT',
    'Arabic' => 'AR',
    'Russian' => 'RU',
    _ => lang,
  };

  Map<String, dynamic> toJson() => {
    'apiKey': apiKey,
    'useVertexAi': useVertexAi,
    'model': model,
    'sourceLanguage': sourceLanguage,
    'targetLanguage': targetLanguage,
    'glossary': glossary,
    'themeMode': themeMode.name,
    'showJapanese': showJapanese,
    'highAccuracyMode': highAccuracyMode,
    'hapticsEnabled': hapticsEnabled,
  };

  AppSettings copyWith({
    String? apiKey,
    bool? useVertexAi,
    String? model,
    String? sourceLanguage,
    String? targetLanguage,
    String? glossary,
    ThemeMode? themeMode,
    bool? showJapanese,
    bool? highAccuracyMode,
    bool? hapticsEnabled,
  }) {
    return AppSettings(
      apiKey: apiKey ?? this.apiKey,
      useVertexAi: useVertexAi ?? this.useVertexAi,
      model: model ?? this.model,
      sourceLanguage: sourceLanguage ?? this.sourceLanguage,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      glossary: glossary ?? this.glossary,
      themeMode: themeMode ?? this.themeMode,
      showJapanese: showJapanese ?? this.showJapanese,
      highAccuracyMode: highAccuracyMode ?? this.highAccuracyMode,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          apiKey == other.apiKey &&
          useVertexAi == other.useVertexAi &&
          model == other.model &&
          sourceLanguage == other.sourceLanguage &&
          targetLanguage == other.targetLanguage &&
          glossary == other.glossary &&
          themeMode == other.themeMode &&
          showJapanese == other.showJapanese &&
          highAccuracyMode == other.highAccuracyMode &&
          hapticsEnabled == other.hapticsEnabled;

  @override
  int get hashCode => Object.hash(
    apiKey,
    useVertexAi,
    model,
    sourceLanguage,
    targetLanguage,
    glossary,
    themeMode,
    showJapanese,
    highAccuracyMode,
    hapticsEnabled,
  );
}
