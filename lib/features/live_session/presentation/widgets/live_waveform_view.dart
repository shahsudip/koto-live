import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';

/// Smooth real-time scrolling audio waveform visualizer for the native mobile recorder dock.
class LiveWaveformView extends StatefulWidget {
  const LiveWaveformView({
    required this.level,
    required this.isRecording,
    required this.isPaused,
    super.key,
  });

  final double level;
  final bool isRecording;
  final bool isPaused;

  @override
  State<LiveWaveformView> createState() => _LiveWaveformViewState();
}

class _LiveWaveformViewState extends State<LiveWaveformView> {
  static const int _barCount = 36;
  late final List<double> _samples = List<double>.filled(_barCount, 0.08);

  @override
  void didUpdateWidget(covariant LiveWaveformView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isRecording) {
      if (oldWidget.isRecording) {
        for (var i = 0; i < _barCount; i++) {
          _samples[i] = 0.08;
        }
      }
      return;
    }
    if (widget.isPaused) return;

    final clamped = widget.level.clamp(0.0, 1.0);
    // Boost visual responsiveness for normal conversational volume.
    final visual = math.pow(clamped, 0.62).toDouble().clamp(0.10, 1.0);
    for (var i = 0; i < _barCount - 1; i++) {
      _samples[i] = _samples[i + 1];
    }
    _samples[_barCount - 1] = visual;
  }

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final activeColor = widget.isRecording && !widget.isPaused
        ? washi.vermilion
        : washi.hairline;

    return SizedBox(
      height: 36,
      width: double.infinity,
      child: CustomPaint(
        painter: _WaveformPainter(
          samples: _samples,
          activeColor: activeColor,
          mutedColor: washi.hairline,
          isRecording: widget.isRecording && !widget.isPaused,
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({
    required this.samples,
    required this.activeColor,
    required this.mutedColor,
    required this.isRecording,
  });

  final List<double> samples;
  final Color activeColor;
  final Color mutedColor;
  final bool isRecording;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0 || size.height <= 0) return;
    final count = samples.length;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.56).clamp(2.0, 5.0);
    final midY = size.height / 2;

    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final amp = isRecording ? samples[i] : 0.08;
      final barHeight = (amp * size.height).clamp(4.0, size.height);
      final x = i * slotWidth + (slotWidth - barWidth) / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, midY - barHeight / 2, barWidth, barHeight),
        Radius.circular(barWidth / 2),
      );
      // Slight fade on older bars at the left edge for a modern recorder feel.
      final fade = isRecording ? (0.35 + 0.65 * (i / count)) : 0.5;
      paint.color = (isRecording ? activeColor : mutedColor).withValues(
        alpha: fade,
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) => true;
}
