import 'dart:io';

import 'package:http/http.dart' as http;

/// Downloads [installerUrl] to temp folder and launches the Windows Inno Setup updater.
Future<String?> downloadAndLaunchWindowsInstaller(String installerUrl) async {
  if (!Platform.isWindows) {
    return 'Direct installer launch is supported on Windows. Please open the release link on this platform.';
  }
  final resp = await http
      .get(Uri.parse(installerUrl))
      .timeout(const Duration(minutes: 3));
  if (resp.statusCode < 200 || resp.statusCode >= 300) {
    return 'Download failed (HTTP ${resp.statusCode}).';
  }
  final tmpFile = File(
    '${Directory.systemTemp.path}\\KotoLive-Setup-Update.exe',
  );
  await tmpFile.writeAsBytes(resp.bodyBytes, flush: true);
  await Process.start(
    tmpFile.path,
    const ['/SILENT', '/CLOSEAPPLICATIONS'],
    mode: ProcessStartMode.detached,
  );
  exit(0);
}
