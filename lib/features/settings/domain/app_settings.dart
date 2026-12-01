import 'package:flutter/material.dart';

/// Immutable application settings persisted across sessions.
@immutable
class AppSettings {
  const AppSettings({
    required this.apiKey,
    required this.useVertexAi,
    required this.model,
    required this.glossary,
    required this.themeMode,
    required this.showJapanese,
  });

  factory AppSettings.defaults() => const AppSettings(
        apiKey: '',
        useVertexAi: true,
        model: 'gemini-3.5-flash-lite',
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
    return AppSettings(
      apiKey: (json['apiKey'] as String? ?? '').trim(),
      useVertexAi: json['useVertexAi'] as bool? ?? true,
      model: (json['model'] as String? ?? 'gemini-3.5-flash-lite').trim(),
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

  final String apiKey;
  final bool useVertexAi;
  final String model;
  final String glossary;
  final ThemeMode themeMode;
  final bool showJapanese;

  bool get hasApiKey => apiKey.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'apiKey': apiKey,
        'useVertexAi': useVertexAi,
        'model': model,
        'glossary': glossary,
        'themeMode': themeMode.name,
        'showJapanese': showJapanese,
      };

  AppSettings copyWith({
    String? apiKey,
    bool? useVertexAi,
    String? model,
    String? glossary,
    ThemeMode? themeMode,
    bool? showJapanese,
  }) {
    return AppSettings(
      apiKey: apiKey ?? this.apiKey,
      useVertexAi: useVertexAi ?? this.useVertexAi,
      model: model ?? this.model,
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
          glossary == other.glossary &&
          themeMode == other.themeMode &&
          showJapanese == other.showJapanese;

  @override
  int get hashCode =>
      Object.hash(apiKey, useVertexAi, model, glossary, themeMode, showJapanese);
}
