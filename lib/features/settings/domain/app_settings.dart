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
  });

  factory AppSettings.defaults() => const AppSettings(
        apiKey: '',
        useVertexAi: true,
        model: 'gemini-3.5-flash-lite',
        sourceLanguage: 'Auto-Detect',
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
    final src = (json['sourceLanguage'] as String? ?? 'Auto-Detect').trim();
    final dst = (json['targetLanguage'] as String? ?? 'English').trim();
    return AppSettings(
      apiKey: (json['apiKey'] as String? ?? '').trim(),
      useVertexAi: json['useVertexAi'] as bool? ?? true,
      model: (json['model'] as String? ?? 'gemini-3.5-flash-lite').trim(),
      sourceLanguage: sourceLanguages.contains(src) ? src : 'Auto-Detect',
      targetLanguage: targetLanguages.contains(dst) ? dst : 'English',
      glossary: json['glossary'] as String? ?? '',
      themeMode: themeMode,
      showJapanese: json['showJapanese'] as bool? ?? true,
    );
  }

  static const supportedModels = [
    'gemini-3.5-flash-lite',
    'gemini-4-argon',
    'gemini-3.1-flash-lite',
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

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  /// Safe masked label (e.g. `••••••5cXQ`) so the full key is never exposed on screen.
  String get maskedApiKey {
    final k = apiKey.trim();
    if (k.isEmpty) return '';
    if (k.length <= 6) return '••••••';
    return '••••••••••••${k.substring(k.length - 4)}';
  }

  Map<String, dynamic> toJson() => {
        'apiKey': apiKey,
        'useVertexAi': useVertexAi,
        'model': model,
        'sourceLanguage': sourceLanguage,
        'targetLanguage': targetLanguage,
        'glossary': glossary,
        'themeMode': themeMode.name,
        'showJapanese': showJapanese,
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
          showJapanese == other.showJapanese;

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
      );
}
