import 'package:flutter/material.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/data/audio_recorder_service.dart';

/// Tactile Washi bottom control bar with vermilion hanko record action and hairline audio meter.
class RecorderControlBar extends StatelessWidget {
  const RecorderControlBar({
    required this.isRecording,
    required this.isPaused,
    required this.isSaving,
    required this.audioLevel,
    required this.devices,
    required this.selectedDeviceId,
    required this.onToggleRecord,
    required this.onTogglePause,
    required this.onSelectDevice,
    required this.onRefreshDevices,
    super.key,
  });

  final bool isRecording;
  final bool isPaused;
  final bool isSaving;
  final double audioLevel;
  final List<AudioInputOption> devices;
  final String? selectedDeviceId;
  final VoidCallback onToggleRecord;
  final VoidCallback onTogglePause;
  final ValueChanged<String?> onSelectDevice;
  final VoidCallback onRefreshDevices;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    final compact = MediaQuery.sizeOf(context).width < 680;

    return Container(
      decoration: BoxDecoration(
        color: washi.paperElevated,
        border: Border(top: BorderSide(color: washi.hairline)),
      ),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 14),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: isRecording && !isPaused ? audioLevel.clamp(0.0, 1.0) : 0,
                minHeight: 3,
                backgroundColor: washi.hairline,
                color: washi.vermilion,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: isSaving ? null : onToggleRecord,
                      style: FilledButton.styleFrom(
                        backgroundColor: isRecording ? washi.inkPrimary : washi.vermilion,
                        foregroundColor: isRecording ? washi.paper : Colors.white,
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                      icon: Icon(
                        isRecording ? Icons.stop_rounded : Icons.fiber_manual_record_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isSaving
                            ? 'Saving...'
                            : (isRecording ? 'Stop & Archive' : 'Start Listening'),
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
                    ],
                  ],
                ),
                if (devices.isNotEmpty)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compact ? 260 : 320),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: devices.any((d) => d.id == selectedDeviceId)
                                ? selectedDeviceId
                                : devices.first.id,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Audio Input',
                            ),
                            items: devices
                                .map(
                                  (d) => DropdownMenuItem<String>(
                                    value: d.id,
                                    child: Text(
                                      d.label,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: isRecording ? null : onSelectDevice,
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Refresh audio inputs',
                          onPressed: isRecording ? null : onRefreshDevices,
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
