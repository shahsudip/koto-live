import 'dart:convert';

/// Whisper-inspired repetition & hallucination detector (pure Dart, all platforms).
///
/// Mirrors OpenAI Whisper's `compression_ratio_threshold` heuristic by detecting
/// abnormal phrase loops or repeated token runs so the translator can retry at a
/// higher temperature or discard pure-noise hallucinations.
abstract final class HallucinationGuard {
  /// Returns true if [text] looks like a repetitive hallucination loop.
  static bool isRepetitiveHallucination(String text) {
    final cleaned = text.trim();
    if (cleaned.length < 24) return false;

    // 1. Repeated sentence / clause check (e.g. "The coming era... The coming era...")
    final clauses = cleaned
        .split(RegExp(r'[.!?。！？\n]+'))
        .map((c) => c.trim().toLowerCase())
        .where((c) => c.length >= 6)
        .toList();
    if (clauses.length >= 3) {
      final counts = <String, int>{};
      for (final c in clauses) {
        counts[c] = (counts[c] ?? 0) + 1;
        if (counts[c]! >= 3) return true;
      }
      final uniqueRatio = counts.length / clauses.length;
      if (clauses.length >= 4 && uniqueRatio <= 0.45) return true;
    }

    // 2. Character n-gram redundancy ratio (approximates zlib compression ratio > 2.4
    //    across both Japanese and space-delimited languages without dart:io).
    final bytes = utf8.encode(cleaned);
    if (bytes.length < 48) return false;
    const gramLen = 6;
    final totalGrams = cleaned.length - gramLen + 1;
    if (totalGrams <= 0) return false;
    final uniqueGrams = <String>{};
    for (var i = 0; i < totalGrams; i++) {
      uniqueGrams.add(cleaned.substring(i, i + gramLen));
    }
    final compressionApprox = totalGrams / uniqueGrams.length;
    return compressionApprox > 2.4;
  }
}
