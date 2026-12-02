import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:koto_live/core/app_version.dart';
import 'package:koto_live/core/services/installer_launcher_web.dart'
    if (dart.library.io) 'package:koto_live/core/services/installer_launcher_io.dart';

/// Metadata for a newer release fetched from GitHub Releases.
@immutable
class ReleaseUpdateInfo {
  const ReleaseUpdateInfo({
    required this.version,
    required this.whatsNew,
    required this.releasePageUrl,
    this.windowsExeUrl,
    this.androidApkUrl,
  });

  final String version;
  final String whatsNew;
  final String releasePageUrl;
  final String? windowsExeUrl;
  final String? androidApkUrl;
}

/// Immutable state for the in-app update checker and downloader.
@immutable
class AppUpdateState {
  const AppUpdateState({
    this.isChecking = false,
    this.isDownloading = false,
    this.availableUpdate,
    this.statusMessage,
  });

  final bool isChecking;
  final bool isDownloading;
  final ReleaseUpdateInfo? availableUpdate;
  final String? statusMessage;

  AppUpdateState copyWith({
    bool? isChecking,
    bool? isDownloading,
    ReleaseUpdateInfo? availableUpdate,
    String? statusMessage,
    bool clearUpdate = false,
  }) {
    return AppUpdateState(
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      availableUpdate: clearUpdate
          ? null
          : (availableUpdate ?? this.availableUpdate),
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

/// Checks `shahsudip/koto-live-releases` for newer versions and launches 1-click updates.
class AppUpdateNotifier extends Notifier<AppUpdateState> {
  @override
  AppUpdateState build() => const AppUpdateState();

  Future<void> checkForUpdates({bool silentIfUpToDate = false}) async {
    state = state.copyWith(
      isChecking: true,
      statusMessage: 'Checking for updates...',
    );
    try {
      final resp = await http
          .get(
            Uri.parse(AppVersion.latestReleaseApi),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 12));
      if (!ref.mounted) return;

      if (resp.statusCode != 200) {
        state = state.copyWith(
          isChecking: false,
          statusMessage: silentIfUpToDate
              ? null
              : 'Could not reach update server (HTTP ${resp.statusCode}).',
        );
        return;
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) {
        state = state.copyWith(isChecking: false);
        return;
      }

      final tag = (decoded['tag_name'] as String? ?? '').trim();
      final body = (decoded['body'] as String? ?? '').trim();
      final htmlUrl =
          (decoded['html_url'] as String? ?? AppVersion.latestReleasePage)
              .trim();
      final assets = decoded['assets'] as List<dynamic>? ?? const [];

      String? exeUrl;
      String? apkUrl;
      for (final item in assets.whereType<Map<String, dynamic>>()) {
        final name = (item['name'] as String? ?? '').toLowerCase();
        final url = item['browser_download_url'] as String?;
        if (url == null) continue;
        if (name.endsWith('.exe')) exeUrl = url;
        if (name.endsWith('.apk')) apkUrl = url;
      }

      if (tag.isNotEmpty && AppVersion.isNewer(tag)) {
        state = state.copyWith(
          isChecking: false,
          availableUpdate: ReleaseUpdateInfo(
            version: tag,
            whatsNew: body.isEmpty
                ? 'Bug fixes and performance improvements.'
                : body,
            releasePageUrl: htmlUrl,
            windowsExeUrl: exeUrl,
            androidApkUrl: apkUrl,
          ),
          statusMessage: 'New version $tag is available!',
        );
      } else {
        state = state.copyWith(
          isChecking: false,
          clearUpdate: true,
          statusMessage: silentIfUpToDate
              ? null
              : 'You are on the latest version (v${AppVersion.current}).',
        );
      }
    } on Exception catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isChecking: false,
        statusMessage: silentIfUpToDate ? null : 'Update check failed: $e',
      );
    }
  }

  Future<void> installAvailableUpdate() async {
    final info = state.availableUpdate;
    if (info == null) return;
    final exeUrl = info.windowsExeUrl;
    if (exeUrl == null || exeUrl.isEmpty) {
      state = state.copyWith(
        statusMessage:
            'Open ${info.releasePageUrl} to download ${info.version}.',
      );
      return;
    }

    state = state.copyWith(
      isDownloading: true,
      statusMessage: 'Downloading ${info.version} installer...',
    );
    final err = await downloadAndLaunchWindowsInstaller(exeUrl);
    if (!ref.mounted) return;
    if (err != null) {
      state = state.copyWith(isDownloading: false, statusMessage: err);
    }
  }
}

final appUpdateProvider = NotifierProvider<AppUpdateNotifier, AppUpdateState>(
  AppUpdateNotifier.new,
);
