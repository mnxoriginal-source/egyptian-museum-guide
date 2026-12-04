import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Size;

import 'package:egyptian_museum_guide/core/network/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:egyptian_museum_guide/app/app.dart';
import 'package:egyptian_museum_guide/app/localization/app_strings.dart';
import 'package:egyptian_museum_guide/app/providers.dart';
import 'package:egyptian_museum_guide/app/theme/app_theme.dart';
import 'package:egyptian_museum_guide/core/config/app_config.dart';
import 'package:egyptian_museum_guide/core/storage/secure_store.dart';
import 'package:egyptian_museum_guide/features/audio_guide/application/audio_guide_controller.dart';
import 'package:egyptian_museum_guide/features/audio_guide/data/audio_downloads.dart';
import 'package:egyptian_museum_guide/features/audio_guide/data/audio_engines.dart';
import 'package:egyptian_museum_guide/shared/models/visit_models.dart';
import 'package:egyptian_museum_guide/features/access/data/access_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAudioEngine implements AudioEngine {
  final positionCtrl = StreamController<Duration>.broadcast();
  final completedCtrl = StreamController<bool>.broadcast();
  final calls = <String>[];

  @override
  Stream<Duration> get position => positionCtrl.stream;
  @override
  Stream<bool> get completed => completedCtrl.stream;
  @override
  Future<Duration?> load(String source, {required bool isFile}) async {
    calls.add('load:$source:$isFile');
    return const Duration(seconds: 90);
  }

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> setSpeed(double speed) async => calls.add('speed:$speed');
  @override
  Future<void> dispose() async {}
}

class FakeSpeechEngine implements SpeechEngine {
  final spoken = <String>[];
  VoidCallback? done;
  int stops = 0;

  @override
  Future<bool> isLanguageAvailable(AppLocale locale) async => true;
  @override
  Future<void> speak(String text, {required AppLocale locale, required double rate}) async => spoken.add(text);
  @override
  Future<void> stop() async => stops++;
  @override
  set onDone(VoidCallback? callback) => done = callback;
  @override
  set onError(VoidCallback? callback) {}
}

class FakeDownloads implements AudioDownloads {
  final local = <String, String>{};
  @override
  bool get supported => true;
  @override
  Future<String?> localPath(String url) async => local[url];
  @override
  Future<String> download(String url) async => local[url] = '/tmp/${url.hashCode}.mp3';
  @override
  Future<void> remove(String url) async => local.remove(url);
}

const testConfig = AppConfig(apiBaseUrl: 'https://api.museum.test');

/// Responses of the default fake API: the visit session is active and the server
/// catalog is empty (so the bundled catalog is shown).
Object? defaultApiResponse(String method, String path) {
  if (path == '/api/access/session') {
    return {'status': 'active', 'session_id': 's1', 'expires_at': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String()};
  }
  if (path == '/api/catalog') return {'categories': [], 'artifacts': []};
  if (path == '/api/map') return {'floors': [], 'halls': [], 'connections': []};
  if (path == '/api/me/favorites' || path == '/api/me/progress') return {'artifact_ids': []};
  if (path == '/api/notifications') return [];
  return {};
}

/// Fake museum API. [handler] may answer a request (return null to fall back to
/// the defaults); put "_http" in a map response to set the status code.
http.Client fakeApi([Object? Function(String method, String path, Map<String, dynamic> body)? handler, List<http.Request>? log]) =>
    MockClient((req) async {
      log?.add(req);
      final body = req.body.isEmpty ? <String, dynamic>{} : (jsonDecode(req.body) as Map<String, dynamic>);
      final res = handler?.call(req.method, req.url.path, body) ?? defaultApiResponse(req.method, req.url.path);
      var status = 200;
      if (res is Map && res.containsKey('_http')) status = (Map.of(res).remove('_http') as int);
      final out = res is Map ? (Map.of(res)..remove('_http')) : res;
      return http.Response(jsonEncode(out), status, headers: {'content-type': 'application/json'});
    });

/// Platform-free overrides shared by widget tests.
Future<List<Object>> baseOverrides({
  Map<String, Object> prefs = const {},
  SecureStore? secure,
  AppConfig config = testConfig,
  http.Client? api,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  return [
    appConfigProvider.overrideWithValue(config),
    apiClientProvider.overrideWithValue(ApiClient(config: config, httpClient: api ?? fakeApi())),
    sharedPreferencesProvider.overrideWithValue(sp),
    secureStoreProvider.overrideWithValue(secure ?? InMemorySecureStore()),
    connectivityProvider.overrideWith((ref) => Stream.value(true)),
    appThemeProvider.overrideWithValue(const AppTheme(useGoogleFonts: false)),
    audioEngineProvider.overrideWithValue(FakeAudioEngine()),
    speechEngineProvider.overrideWithValue(FakeSpeechEngine()),
    audioDownloadsProvider.overrideWithValue(FakeDownloads()),
  ];
}

/// Stores a still-valid visit session so the guard lets the app open.
Future<InMemorySecureStore> storeWithSession({Duration validFor = const Duration(hours: 2)}) async {
  final store = InMemorySecureStore();
  await store.write(
    AccessRepository.storageKey,
    '{"token":"${'t' * 43}","session_id":"s1","expires_at":"${DateTime.now().add(validFor).toUtc().toIso8601String()}"}',
  );
  return store;
}

Future<void> pumpApp(WidgetTester tester, List<Object> overrides, {Size size = const Size(420, 900)}) async {
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides.cast(),
    retry: (_, _) => null,
    child: const MuseumGuideApp(),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

AccessSession sessionValidFor(Duration d) =>
    AccessSession(token: 't' * 43, sessionId: 's1', expiresAt: DateTime.now().add(d));
