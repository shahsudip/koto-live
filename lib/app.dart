import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/theme/washi_theme.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';
import 'package:koto_live/routing/app_router.dart';

/// Root widget wiring the Washi Editorial theme and adaptive GoRouter shell.
class KotoLiveApp extends ConsumerWidget {
  const KotoLiveApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(
      settingsProvider.select((s) => s.settings.themeMode),
    );
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Koto Live — JP -> EN Studio',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: WashiTheme.light(),
      darkTheme: WashiTheme.dark(),
      routerConfig: router,
    );
  }
}
