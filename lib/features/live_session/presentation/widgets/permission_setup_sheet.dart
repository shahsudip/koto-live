import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/services/app_permission_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';

/// Native mobile bottom sheet explaining and requesting Microphone & Storage permissions.
class PermissionSetupSheet extends ConsumerStatefulWidget {
  const PermissionSetupSheet({super.key});

  static Future<bool> showIfNeeded(
    BuildContext context,
    WidgetRef ref, {
    bool requireStorage = false,
  }) async {
    final perm = ref.read(appPermissionProvider);
    if (!perm.isMobileRuntime) return true;
    final latest = await ref.read(permissionGatewayProvider).checkStatus();
    if (!context.mounted) return latest.microphoneGranted;
    final ready = requireStorage
        ? (latest.microphoneGranted && latest.storageGranted)
        : latest.microphoneGranted;
    if (ready) return true;

    final granted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.washi.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const PermissionSetupSheet(),
    );
    return granted ?? false;
  }

  @override
  ConsumerState<PermissionSetupSheet> createState() =>
      _PermissionSetupSheetState();
}

class _PermissionSetupSheetState extends ConsumerState<PermissionSetupSheet> {
  bool _requesting = false;

  Future<void> _onAllowPressed() async {
    setState(() => _requesting = true);
    final result = await ref.read(appPermissionProvider.notifier).requestAll();
    if (!mounted) return;
    setState(() => _requesting = false);
    if (result.microphoneGranted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final perm = ref.watch(appPermissionProvider);
    final washi = context.washi;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: washi.hairline,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: washi.vermilionSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  color: washi.vermilion,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Permissions Needed',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: washi.inkPrimary,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Allow access so Koto Live can hear speech and save recordings on your phone.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: washi.inkSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _PermissionItemRow(
            icon: Icons.mic_rounded,
            title: 'Microphone',
            subtitle: 'Required to listen to live Japanese speech and meetings.',
            granted: perm.microphoneGranted,
          ),
          const SizedBox(height: 12),
          _PermissionItemRow(
            icon: Icons.folder_outlined,
            title: 'Storage & Audio',
            subtitle: 'Saves original .wav recordings and exported transcripts locally.',
            granted: perm.storageGranted,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: _requesting
                  ? null
                  : (perm.permanentlyDenied
                        ? () {
                            unawaited(
                              ref
                                  .read(appPermissionProvider.notifier)
                                  .openSystemSettings(),
                            );
                          }
                        : _onAllowPressed),
              style: FilledButton.styleFrom(
                backgroundColor: washi.vermilion,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: Icon(
                perm.permanentlyDenied
                    ? Icons.settings_outlined
                    : Icons.check_circle_outline_rounded,
                size: 20,
              ),
              label: Text(
                _requesting
                    ? 'Requesting...'
                    : (perm.permanentlyDenied
                          ? 'Open Android Settings'
                          : 'Allow Microphone & Storage'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () {
                ref.read(appPermissionProvider.notifier).markPrompted();
                Navigator.of(context).pop(false);
              },
              child: Text(
                'Not Now',
                style: TextStyle(color: washi.inkSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionItemRow extends StatelessWidget {
  const _PermissionItemRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;

  @override
  Widget build(BuildContext context) {
    final washi = context.washi;
    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: washi.paperElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: washi.hairline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: washi.inkPrimary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: washi.inkPrimary,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: washi.inkSecondary,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 8,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: granted ? washi.paper : washi.vermilionSoft,
              borderRadius: BorderRadius.circular(999),
              border: granted ? Border.all(color: washi.hairline) : null,
            ),
            child: Text(
              granted ? 'Allowed' : 'Required',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: granted ? washi.inkSecondary : washi.vermilion,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
