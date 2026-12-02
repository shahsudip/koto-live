import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/result/result.dart';
import 'package:koto_live/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences seam overridden once in `main.dart`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  ),
);

/// Single write path for reading and saving [AppSettings].
class SettingsRepository {
  SettingsRepository(this._prefs);

  static const _storageKey = 'koto_live_settings_v1';
  final SharedPreferences _prefs;

  AppSettings load() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return AppSettings.defaults();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
      return AppSettings.defaults();
    } on FormatException {
      return AppSettings.defaults();
    }
  }

  Future<Result<void, StorageFailure>> save(AppSettings settings) async {
    try {
      await _prefs.setString(_storageKey, jsonEncode(settings.toJson()));
      return const Ok(null);
    } on Exception catch (e) {
      return Err(
        StorageFailure(
          code: 'settings_write',
          message: 'Could not save settings: $e',
        ),
      );
    }
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(sharedPreferencesProvider)),
);
