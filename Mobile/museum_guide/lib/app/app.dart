import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/access/application/access_controller.dart';
import '../features/settings/application/preferences_controller.dart';
import 'localization/app_strings.dart';
import 'router.dart';
import 'theme/app_theme.dart';

final appThemeProvider = Provider<AppTheme>((ref) => const AppTheme());

class MuseumGuideApp extends ConsumerStatefulWidget {
  const MuseumGuideApp({super.key});

  @override
  ConsumerState<MuseumGuideApp> createState() => _MuseumGuideAppState();
}

class _MuseumGuideAppState extends ConsumerState<MuseumGuideApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check the visit session with the server whenever the app returns.
    if (state == AppLifecycleState.resumed) ref.read(accessControllerProvider.notifier).revalidate();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final router = ref.watch(routerProvider);
    final theme = ref.watch(appThemeProvider);
    final arabic = prefs.locale == AppLocale.ar;
    final strings = AppStrings(prefs.locale);

    return MaterialApp.router(
      title: strings.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: prefs.locale.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: prefs.themeMode,
      theme: theme.build(brightness: Brightness.light, arabic: arabic, highContrast: prefs.highContrast),
      darkTheme: theme.build(brightness: Brightness.dark, arabic: arabic, highContrast: prefs.highContrast),
      highContrastTheme: theme.build(brightness: Brightness.light, arabic: arabic, highContrast: true),
      highContrastDarkTheme: theme.build(brightness: Brightness.dark, arabic: arabic, highContrast: true),
      themeAnimationDuration: prefs.reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // Combine the system text scale with the in-app setting, capped for layout safety.
        final systemScale = media.textScaler.scale(1);
        final scale = (systemScale * prefs.textScale).clamp(0.85, 2.0);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: media.disableAnimations || prefs.reduceMotion,
            highContrast: media.highContrast || prefs.highContrast,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
