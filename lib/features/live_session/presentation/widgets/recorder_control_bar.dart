import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:koto_live/core/layout/window_size_class.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';
import 'package:koto_live/features/live_session/presentation/widgets/live_waveform_view.dart';

/// Adaptive native recorder dock:
/// - Medium/Expanded/Large (`>= 600px`): studio transport bar with timer, VU meter, and input picker.
/// - Compact (`< 600px`): tactile circular Record dock with waveform VU meter, timer, and quick sheets.
class RecorderControlBar extends StatelessWidget {
  const RecorderControlBar({
    required this.isRecording,
    required this.isPaused,
    required this.isSaving,
    required this.audioLevel,
    required this.elapsedLabel,
    required this.devices,
    required this.selectedDeviceId,
    required this.onToggleRecord,
    required this.onTogglePause,
    required this.onSelectDevice,
    required this.onRefreshDevices,
    required this.onOpenSessions,
    required this.onOpenSettings,
    super.key,
  });

  final bool isRecording;
  final bool isPaused;
  final bool isSaving;
  final double audioLevel;
  final String elapsedLabel;
  final List<AudioInputOption> devices;
  final String? selectedDeviceId;
  final VoidCallback onToggleRecord;
  final VoidCallback onTogglePause;
  final ValueChanged<String?> onSelectDevice;
  final VoidCallback onRefreshDevices;
  final VoidCallback onOpenSessions;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final isCompact = windowSizeClassOf(context).isCompact;
    if (isCompact) {
      return _MobileRecorderDock(
        isRecording: isRecording,
        isPaused: isPaused,
        isSaving: isSaving,
        audioLevel: audioLevel,
        elapsedLabel: elapsedLabel,
        onToggleRecord: onToggleRecord,
        onTogglePause: onTogglePause,
        onOpenSessions: onOpenSessions,
        onOpenSettings: onOpenSettings,
      );
    }
    return _DesktopTransportBar(
      isRecording: isRecording,
      isPaused: isPaused,
      isSaving: isSaving,
      audioLevel: audioLevel,
      elapsedLabel: elapsedLabel,
      devices: devices,
      selectedDeviceId: selectedDeviceId,
      onToggleRecord: onToggleRecord,
      onTogglePause: onTogglePause,
      onSelectDevice: onSelectDevice,
      onRefreshDevices: onRefreshDevices,
    );
  }
}

class _DesktopTransportBar extends StatelessWidget {
  const _DesktopTransportBar({
    required this.isRecording,
    required this.isPaused,
    required this.isSaving,
    required this.audioLevel,
    required this.elapsedLabel,
    required this.devices,
    required this.selectedDeviceId,
    required this.onToggleRecord,
    required this.onTogglePause,
    required this.onSelectDevice,
    required this.onRefreshDevices,
  });

  final bool isRecording;
  final bool isPaused;
  final bool isSaving;
  final double audioLevel;
  final String elapsedLabel;
  final List<AudioInputOption> devices;
  final String? selectedDeviceId;
  final VoidCallback onToggleRecord;
  final VoidCallback onTogglePause;
  final ValueChanged<String?> onSelectDevice;
  final VoidCallback onRefreshDevices;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final activeLevel = isRecording && !isPaused
        ? audioLevel.clamp(0.0, 1.0)
        : 0.0;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: washi.paperElevated,
        border: Border(top: BorderSide(color: washi.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        child: Row(
          children: [
            FilledButton.icon(
              onPressed: isSaving ? null : onToggleRecord,
              style: FilledButton.styleFrom(
                backgroundColor: isRecording
                    ? washi.inkPrimary
                    : washi.vermilion,
                foregroundColor: isRecording
                    ? washi.paperElevated
                    : Colors.white,
              ),
              icon: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      isRecording
                          ? Icons.stop_rounded
                          : Icons.fiber_manual_record_rounded,
                      size: 18,
                    ),
              label: Text(
                isSaving
                    ? 'Saving...'
                    : (isRecording ? 'Stop & Enhance' : 'Start Listening'),
              ),
            ),
            if (isRecording) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onTogglePause,
                icon: Icon(
                  isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: 18,
                ),
                label: Text(isPaused ? 'Resume' : 'Pause'),
              ),
              const SizedBox(width: 12),
              _ElapsedClockPill(
                label: elapsedLabel,
                isPaused: isPaused,
              ),
            ],
            const SizedBox(width: 14),
            _SymmetricVuMeter(level: activeLevel, barCount: 12),
            const SizedBox(width: 14),
            if (devices.isNotEmpty) ...[
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: DropdownButtonFormField<String>(
                      initialValue: devices.any((d) => d.id == selectedDeviceId)
                          ? selectedDeviceId
                          : devices.first.id,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(
                          Icons.mic_none_rounded,
                          size: 18,
                          color: washi.inkMuted,
                        ),
                        contentPadding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                      items: devices
                          .map(
                            (d) => DropdownMenuItem<String>(
                              value: d.id,
                              child: Text(
                                d.label,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: washi.inkPrimary,
                                      fontSize: 13,
                                    ),
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: isRecording ? null : onSelectDevice,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Refresh audio inputs',
                onPressed: isRecording ? null : onRefreshDevices,
                icon: const Icon(Icons.refresh_rounded, size: 19),
              ),
            ] else
              const Spacer(),
          ],
        ),
      ),
    );
  }
}

class _MobileRecorderDock extends StatelessWidget {
  const _MobileRecorderDock({
    required this.isRecording,
    required this.isPaused,
    required this.isSaving,
    required this.audioLevel,
    required this.elapsedLabel,
    required this.onToggleRecord,
    required this.onTogglePause,
    required this.onOpenSessions,
    required this.onOpenSettings,
  });

  final bool isRecording;
  final bool isPaused;
  final bool isSaving;
  final double audioLevel;
  final String elapsedLabel;
  final VoidCallback onToggleRecord;
  final VoidCallback onTogglePause;
  final VoidCallback onOpenSessions;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final motion = context.washiMotion;
    final activeLevel = isRecording && !isPaused
        ? audioLevel.clamp(0.0, 1.0)
        : 0.0;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: washi.paperElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: washi.hairline)),
        boxShadow: [
          BoxShadow(
            color: washi.inkPrimary.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: LiveWaveformView(
                    level: activeLevel,
                    isRecording: isRecording,
                    isPaused: isPaused,
                  ),
                ),
                if (isRecording) ...[
                  const SizedBox(width: 12),
                  _ElapsedClockPill(
                    label: elapsedLabel,
                    isPaused: isPaused,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SizedBox(
                  width: 64,
                  child: isRecording
                      ? _DockCircleButton(
                          icon: isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          label: isPaused ? 'Resume' : 'Pause',
                          onPressed: () {
                            unawaited(HapticFeedback.selectionClick());
                            onTogglePause();
                          },
                        )
                      : const SizedBox.shrink(),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      label: isRecording ? 'Stop & Enhance' : 'Start Listening',
                      child: Material(
                        color: Colors.transparent,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: isSaving
                              ? null
                              : () {
                                  unawaited(HapticFeedback.mediumImpact());
                                  onToggleRecord();
                                },
                          child: AnimatedContainer(
                            duration: motion.resolve(context, motion.medium),
                            curve: motion.standardCurve,
                            width: 68,
                            height: 68,
                            padding: const EdgeInsetsDirectional.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isRecording
                                    ? washi.vermilion
                                    : washi.vermilion.withValues(alpha: 0.35),
                                width: isRecording ? 2.5 : 1.5,
                              ),
                            ),
                            child: AnimatedContainer(
                              duration: motion.resolve(context, motion.medium),
                              curve: motion.standardCurve,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isRecording
                                    ? washi.vermilionSoft
                                    : washi.vermilion,
                              ),
                              child: Center(
                                child: isSaving
                                    ? SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: washi.vermilion,
                                        ),
                                      )
                                    : Icon(
                                        isRecording
                                            ? Icons.stop_rounded
                                            : Icons.mic_rounded,
                                        size: 30,
                                        color: isRecording
                                            ? washi.vermilion
                                            : Colors.white,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isSaving
                          ? 'Saving'
                          : (isRecording ? 'Stop' : 'Tap to Listen'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: isRecording
                            ? washi.vermilion
                            : washi.inkSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 64),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ElapsedClockPill extends StatelessWidget {
  const _ElapsedClockPill({required this.label, required this.isPaused});

  final String label;
  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final accent = isPaused ? washi.warning : washi.vermilion;
    final bg = isPaused ? washi.warningSoft : washi.vermilionSoft;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 9,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPaused ? Icons.pause_rounded : Icons.fiber_manual_record_rounded,
            size: 10,
            color: accent,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.jetBrainsMono(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: washi.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DockCircleButton extends StatelessWidget {
  const _DockCircleButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: label,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: washi.paper,
            side: BorderSide(color: washi.hairline),
          ),
          icon: Icon(icon, size: 22, color: washi.inkPrimary),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: washi.inkSecondary,
          ),
        ),
      ],
    );
  }
}

class _SymmetricVuMeter extends StatelessWidget {
  const _SymmetricVuMeter({
    required this.level,
    this.barCount = 16,
  });

  final double level;
  final int barCount;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final motion = context.washiMotion;
    final half = barCount / 2;

    return SizedBox(
      height: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(barCount, (i) {
          final distFromCenter = ((i + 0.5) - half).abs() / half;
          final threshold = distFromCenter * 0.92;
          final isLit = level > threshold && level > 0.02;
          final height = isLit
              ? (6 + (1 - distFromCenter) * 12 * level).clamp(6.0, 18.0)
              : 4.0;
          return AnimatedContainer(
            duration: motion.resolve(context, motion.fast),
            curve: motion.standardCurve,
            width: 3.5,
            height: height,
            margin: const EdgeInsetsDirectional.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: isLit ? washi.vermilion : washi.hairlineStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        }),
      ),
    );
  }
}
