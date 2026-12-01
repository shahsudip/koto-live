import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:koto_live/core/layout/window_size_class.dart';
import 'package:koto_live/core/services/app_update_service.dart';
import 'package:koto_live/core/services/window_overlay_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/presentation/live_session_notifier.dart';
import 'package:koto_live/features/live_session/presentation/live_session_screen.dart';
import 'package:koto_live/features/live_session/presentation/widgets/mini_caption_overlay.dart';
import 'package:koto_live/features/sessions/presentation/sessions_screen.dart';
import 'package:koto_live/features/settings/presentation/settings_screen.dart';

/// App-wide GoRouter:
/// - Compact (< 600px, Mobile): Native 3-tab Material 3 NavigationBar (Studio / Recordings / Settings).
/// - Medium+ (>= 600px, Desktop): Compact native Studio utility (no webpage sidebar).
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/live',
    routes: [
      GoRoute(
        path: '/live',
        builder: (context, state) => const _AdaptiveRootShell(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Route not found: ${state.uri}')),
    ),
  );
});

class _AdaptiveRootShell extends ConsumerStatefulWidget {
  const _AdaptiveRootShell();

  @override
  ConsumerState<_AdaptiveRootShell> createState() => _AdaptiveRootShellState();
}

class _AdaptiveRootShellState extends ConsumerState<_AdaptiveRootShell> {
  int _mobileTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isMini = ref.watch(overlayModeProvider.select((s) => s.isMiniMode));
    if (isMini) {
      return const MiniCaptionOverlay();
    }

    final sizeClass = windowSizeClassOf(context);
    if (!sizeClass.isCompact) {
      return const LiveSessionScreen();
    }

    final washi = context.washi;
    final isRecording = ref.watch(
      liveSessionProvider.select((s) => s.isRecording),
    );
    final hasUpdate = ref.watch(
      appUpdateProvider.select((s) => s.availableUpdate != null),
    );

    return Scaffold(
      backgroundColor: washi.paper,
      body: IndexedStack(
        index: _mobileTabIndex,
        children: const [
          LiveSessionScreen(),
          SessionsScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _mobileTabIndex,
        height: 66,
        backgroundColor: washi.paperElevated,
        indicatorColor: washi.vermilionSoft,
        surfaceTintColor: Colors.transparent,
        onDestinationSelected: (index) {
          if (index == _mobileTabIndex) return;
          unawaited(HapticFeedback.selectionClick());
          setState(() => _mobileTabIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: isRecording,
              backgroundColor: washi.vermilion,
              child: const Icon(Icons.graphic_eq_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: isRecording,
              backgroundColor: washi.vermilion,
              child: Icon(Icons.graphic_eq_rounded, color: washi.vermilion),
            ),
            label: 'Studio',
          ),
          NavigationDestination(
            icon: const Icon(Icons.library_books_outlined),
            selectedIcon: Icon(
              Icons.library_books_rounded,
              color: washi.vermilion,
            ),
            label: 'Recordings',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: hasUpdate,
              backgroundColor: washi.vermilion,
              child: const Icon(Icons.tune_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: hasUpdate,
              backgroundColor: washi.vermilion,
              child: Icon(Icons.tune_rounded, color: washi.vermilion),
            ),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
