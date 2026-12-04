import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/config/app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Centralised error reporting: log framework and async errors. Hook a crash
  // reporter here (e.g. Sentry) when one is configured.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught: $error\n$stack');
    return true;
  };

  final config = AppConfig.fromEnvironment();
  if (!config.isBackendConfigured) {
    debugPrint('API_BASE_URL is not set: running with the bundled offline catalog only. '
        'Pass --dart-define-from-file=env/dev.json (see run/start.ps1).');
  }
  final prefs = await SharedPreferences.getInstance();

  runApp(ProviderScope(
    overrides: [
      buildConfigProvider.overrideWithValue(config),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    // Repositories handle their own retries/fallbacks; avoid silent auto-retry loops.
    retry: (_, _) => null,
    child: const MuseumGuideApp(),
  ));
}
