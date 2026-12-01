import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:koto_live/core/services/window_overlay_service.dart';
import 'package:koto_live/features/live_session/presentation/live_session_screen.dart';
import 'package:koto_live/features/live_session/presentation/widgets/mini_caption_overlay.dart';

/// App-wide GoRouter opening directly into the native Studio (no webpage sidebar).
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/live',
    routes: [
      GoRoute(
        path: '/live',
        builder: (context, state) => const _NativeRootShell(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Route not found: ${state.uri}')),
    ),
  );
});

class _NativeRootShell extends ConsumerWidget {
  const _NativeRootShell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMini = ref.watch(overlayModeProvider.select((s) => s.isMiniMode));
    if (isMini) {
      return const MiniCaptionOverlay();
    }
    return const LiveSessionScreen();
  }
}
