// Dependency injection root. `main.dart` overrides the platform-backed providers;
// tests override them with fakes.
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/local_cache.dart';
import '../core/storage/secure_store.dart';
import '../features/access/data/access_repository.dart';
import '../features/artifacts/data/catalog_repository.dart';

/// Settings baked in at build time (--dart-define). Overridden in main().
final buildConfigProvider = Provider<AppConfig>((ref) => AppConfig.fromEnvironment());

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider in main()'),
);

final localCacheProvider = Provider<LocalCache>((ref) => LocalCache(ref.watch(sharedPreferencesProvider)));

final secureStoreProvider = Provider<SecureStore>((ref) => FlutterSecureStore());

/// API address chosen on the device (access screen → server address); null = build default.
class ServerUrlController extends Notifier<String?> {
  @override
  String? build() => ref.watch(localCacheProvider).readString(LocalCache.serverUrlKey);

  /// Normalises what a person typed: trims, adds http:// when no scheme was given,
  /// drops trailing slashes. Returns null if it is not an acceptable API URL.
  static String? normalize(String input) {
    var url = input.trim();
    if (url.isEmpty) return null;
    if (!url.contains('://')) url = 'http://$url';
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return AppConfig.isAcceptableApiUrl(url) ? url : null;
  }

  /// Saves a new address. Returns false if it is not acceptable.
  Future<bool> set(String input) async {
    final url = normalize(input);
    if (url == null) return false;
    await ref.read(localCacheProvider).writeString(LocalCache.serverUrlKey, url);
    state = url;
    return true;
  }

  Future<void> reset() async {
    await ref.read(localCacheProvider).remove(LocalCache.serverUrlKey);
    state = null;
  }
}

final serverUrlProvider = NotifierProvider<ServerUrlController, String?>(ServerUrlController.new);

/// Effective configuration: the build settings with the device's saved API address.
final appConfigProvider = Provider<AppConfig>((ref) {
  final base = ref.watch(buildConfigProvider);
  final url = ref.watch(serverUrlProvider);
  return url == null ? base : base.copyWith(apiBaseUrl: url);
});

/// Holds the signed-in staff member's JWT (set by StaffController, read by ApiClient).
class StaffTokenHolder {
  String? token;
}

final staffTokenProvider = Provider<StaffTokenHolder>((ref) => StaffTokenHolder());

final apiClientProvider = Provider<ApiClient>((ref) {
  final holder = ref.watch(staffTokenProvider);
  return ApiClient(config: ref.watch(appConfigProvider), staffToken: () => holder.token);
});

final accessRepositoryProvider = Provider<AccessRepository>((ref) => AccessRepository(
      client: ref.watch(apiClientProvider),
      store: ref.watch(secureStoreProvider),
      config: ref.watch(appConfigProvider),
    ));

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  return CatalogRepository(
    cache: ref.watch(localCacheProvider),
    remote: config.isBackendConfigured ? ApiCatalogRemoteSource(ref.watch(apiClientProvider)) : null,
  );
});

/// true = online. Starts optimistic; connectivity_plus reports interface state only.
final connectivityProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  bool online(List<ConnectivityResult> r) => r.any((c) => c != ConnectivityResult.none);
  try {
    yield online(await connectivity.checkConnectivity());
  } on Object {
    yield true;
  }
  yield* connectivity.onConnectivityChanged.map(online);
});
