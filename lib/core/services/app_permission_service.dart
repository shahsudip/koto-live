import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// Immutable snapshot of runtime permissions required for mobile capture and local saving.
@immutable
class AppPermissionState {
  const AppPermissionState({
    this.isMobileRuntime = false,
    this.checked = false,
    this.microphoneGranted = true,
    this.storageGranted = true,
    this.permanentlyDenied = false,
    this.promptedThisSession = false,
  });

  final bool isMobileRuntime;
  final bool checked;
  final bool microphoneGranted;
  final bool storageGranted;
  final bool permanentlyDenied;
  final bool promptedThisSession;

  bool get allRequiredGranted => microphoneGranted && storageGranted;

  AppPermissionState copyWith({
    bool? isMobileRuntime,
    bool? checked,
    bool? microphoneGranted,
    bool? storageGranted,
    bool? permanentlyDenied,
    bool? promptedThisSession,
  }) {
    return AppPermissionState(
      isMobileRuntime: isMobileRuntime ?? this.isMobileRuntime,
      checked: checked ?? this.checked,
      microphoneGranted: microphoneGranted ?? this.microphoneGranted,
      storageGranted: storageGranted ?? this.storageGranted,
      permanentlyDenied: permanentlyDenied ?? this.permanentlyDenied,
      promptedThisSession: promptedThisSession ?? this.promptedThisSession,
    );
  }
}

/// Injectable gateway wrapping `permission_handler` so tests stay deterministic.
abstract class PermissionGateway {
  bool get isMobilePlatform;
  Future<AppPermissionState> checkStatus();
  Future<AppPermissionState> requestAll();
  Future<bool> requestMicrophone();
  Future<bool> openSettings();
}

/// Live OS implementation backed by `permission_handler`.
class SystemPermissionGateway implements PermissionGateway {
  const SystemPermissionGateway();

  @override
  bool get isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<AppPermissionState> checkStatus() async {
    if (!isMobilePlatform) {
      return const AppPermissionState(checked: true);
    }
    try {
      final mic = await Permission.microphone.status;
      final storage = await _checkStorageStatus();
      return AppPermissionState(
        isMobileRuntime: true,
        checked: true,
        microphoneGranted: mic.isGranted,
        storageGranted: storage.isGranted || storage.isLimited,
        permanentlyDenied:
            mic.isPermanentlyDenied || storage.isPermanentlyDenied,
      );
    } on Object {
      return const AppPermissionState(
        isMobileRuntime: true,
        checked: true,
      );
    }
  }

  Future<PermissionStatus> _checkStorageStatus() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final storage = await Permission.storage.status;
      if (storage.isGranted) return storage;
      final audio = await Permission.audio.status;
      if (audio.isGranted || audio.isLimited) return audio;
      return storage;
    }
    return PermissionStatus.granted;
  }

  @override
  Future<AppPermissionState> requestAll() async {
    if (!isMobilePlatform) {
      return const AppPermissionState(checked: true);
    }
    try {
      final mic = await Permission.microphone.request();
      var storage = PermissionStatus.granted;
      if (defaultTargetPlatform == TargetPlatform.android) {
        storage = await Permission.storage.request();
        if (!storage.isGranted) {
          final audio = await Permission.audio.request();
          if (audio.isGranted || audio.isLimited) {
            storage = audio;
          }
        }
        // Best-effort notification permission on Android 13+ (ignored on older SDKs).
        unawaited(Permission.notification.request());
      }
      return AppPermissionState(
        isMobileRuntime: true,
        checked: true,
        microphoneGranted: mic.isGranted,
        storageGranted: storage.isGranted || storage.isLimited,
        permanentlyDenied:
            mic.isPermanentlyDenied || storage.isPermanentlyDenied,
        promptedThisSession: true,
      );
    } on Object {
      return const AppPermissionState(
        isMobileRuntime: true,
        checked: true,
        promptedThisSession: true,
      );
    }
  }

  @override
  Future<bool> requestMicrophone() async {
    if (!isMobilePlatform) return true;
    try {
      final status = await Permission.microphone.request();
      return status.isGranted;
    } on Object {
      return true;
    }
  }

  @override
  Future<bool> openSettings() async {
    if (!isMobilePlatform) return false;
    try {
      return await openAppSettings();
    } on Object {
      return false;
    }
  }
}

final permissionGatewayProvider = Provider<PermissionGateway>(
  (ref) => const SystemPermissionGateway(),
);

class AppPermissionNotifier extends Notifier<AppPermissionState> {
  @override
  AppPermissionState build() {
    final gateway = ref.read(permissionGatewayProvider);
    unawaited(refresh());
    return AppPermissionState(isMobileRuntime: gateway.isMobilePlatform);
  }

  Future<void> refresh() async {
    final next = await ref.read(permissionGatewayProvider).checkStatus();
    if (!ref.mounted) return;
    state = next.copyWith(promptedThisSession: state.promptedThisSession);
  }

  Future<AppPermissionState> requestAll() async {
    final next = await ref.read(permissionGatewayProvider).requestAll();
    if (!ref.mounted) return next;
    state = next;
    return next;
  }

  void markPrompted() {
    state = state.copyWith(promptedThisSession: true);
  }

  Future<bool> openSystemSettings() {
    return ref.read(permissionGatewayProvider).openSettings();
  }
}

final appPermissionProvider =
    NotifierProvider<AppPermissionNotifier, AppPermissionState>(
      AppPermissionNotifier.new,
    );
