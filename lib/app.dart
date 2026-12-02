import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:koto_live/core/theme/washi_theme.dart';
import 'package:koto_live/features/settings/presentation/settings_notifier.dart';
import 'package:koto_live/routing/app_router.dart';

/// Root widget wiring the Washi Editorial theme, edge-to-edge system bars, and GoRouter shell.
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
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: isDark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
