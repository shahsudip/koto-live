import 'package:flutter/services.dart';

/// Cross-platform export helper (copies clean UTF-8 text/SRT to clipboard on all targets).
abstract final class TextExportService {
  static Future<void> copyToClipboard(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
  }
}
