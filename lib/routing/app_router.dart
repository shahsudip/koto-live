import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:koto_live/core/services/window_overlay_service.dart';
import 'package:koto_live/core/theme/washi_tokens.dart';
import 'package:koto_live/features/live_session/presentation/live_session_screen.dart';
import 'package:koto_live/features/live_session/presentation/widgets/mini_caption_overlay.dart';
import 'package:koto_live/features/sessions/presentation/sessions_screen.dart';
import 'package:koto_live/features/settings/presentation/settings_screen.dart';

/// App-wide GoRouter with stateful bottom-bar / rail / desktop-rail adaptive shell.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/live',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AdaptiveWashiShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/live',
                builder: (context, state) => const LiveSessionScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/sessions',
                builder: (context, state) => const SessionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Page not found: ${state.uri}'),
      ),
    ),
  );
});

class _AdaptiveWashiShell extends ConsumerWidget {
  const _AdaptiveWashiShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMini = ref.watch(overlayModeProvider.select((s) => s.isMiniMode));
    if (isMini) {
      return const MiniCaptionOverlay();
    }

    final width = MediaQuery.sizeOf(context).width;
    final washi = context.washi;

    if (width < 600) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          backgroundColor: washi.paperElevated,
          indicatorColor: washi.vermilionSoft,
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onDestinationSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.mic_none_rounded),
              selectedIcon: Icon(Icons.mic_rounded),
              label: 'Live',
            ),
            NavigationDestination(
              icon: Icon(Icons.book_outlined),
              selectedIcon: Icon(Icons.book_rounded),
              label: 'Sessions',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Settings',
            ),
          ],
        ),
      );
    }

    final extended = width >= 1040;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: extended,
            backgroundColor: washi.paperElevated,
            indicatorColor: washi.vermilionSoft,
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onDestinationSelected,
            leading: Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: washi.vermilion,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '言',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (extended) ...[
                    const SizedBox(width: 10),
                    Text(
                      'Koto Live',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 18,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.mic_none_rounded),
                selectedIcon: Icon(Icons.mic_rounded),
                label: Text('Live Studio'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.book_outlined),
                selectedIcon: Icon(Icons.book_rounded),
                label: Text('Sessions'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.tune_rounded),
                selectedIcon: Icon(Icons.tune_rounded),
                label: Text('Settings'),
              ),
            ],
          ),
          VerticalDivider(width: 1, color: washi.hairline),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}
