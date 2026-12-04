import 'dart:async';

import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../domain/catalog.dart';

abstract class CatalogRemoteSource {
  Future<RemoteCatalog> fetch();
}

/// Reads the public catalog from GET /api/catalog. Uploaded media paths ("/uploads/...")
/// are turned into absolute URLs here, so the rest of the app only sees full URLs.
class ApiCatalogRemoteSource implements CatalogRemoteSource {
  ApiCatalogRemoteSource(this._api);

  final ApiClient _api;

  @override
  Future<RemoteCatalog> fetch() async {
    final res = await _api.ok(_api.get('/api/catalog'));
    String? media(Object? url) => _api.config.resolveMediaUrl(url as String?);
    final artifacts = [
      for (final row in (res.map['artifacts'] as List? ?? const []).whereType<Map<String, dynamic>>())
        {
          ...row,
          'image_url': media(row['image_url']),
          'model_url': media(row['model_url']),
          'audio_guides': [
            for (final g in (row['audio_guides'] as List? ?? const []).whereType<Map<String, dynamic>>())
              {...g, 'audio_url': media(g['audio_url'])},
          ],
        },
    ];
    return RemoteCatalog(
      categories: List<Map<String, dynamic>>.from((res.map['categories'] as List? ?? const []).whereType<Map<String, dynamic>>()),
      artifacts: artifacts,
    );
  }
}

class CatalogRepository {
  CatalogRepository({required this.cache, this.remote, this.timeout = const Duration(seconds: 12), DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final LocalCache cache;
  final CatalogRemoteSource? remote;
  final Duration timeout;
  final DateTime Function() _clock;

  /// Instant snapshot for first paint: last synced catalog, else the bundled one.
  CatalogSnapshot local() {
    final json = cache.readJson(LocalCache.catalogKey);
    if (json != null) {
      final snapshot = CatalogSnapshot.fromJson(json);
      if (snapshot.artifacts.isNotEmpty) return snapshot;
    }
    return CatalogSnapshot.bundled();
  }

  /// Fetches from the API, merges with the bundled catalog and caches the result.
  /// Throws if the API is unavailable; callers keep showing [local].
  Future<CatalogSnapshot> refresh() async {
    final source = remote;
    if (source == null) return local();
    final rows = await source.fetch().timeout(timeout);
    final merged = mergeCatalog(rows);
    final snapshot = CatalogSnapshot(
      categories: merged.categories,
      artifacts: merged.artifacts,
      source: CatalogSource.remote,
      fetchedAt: _clock(),
    );
    await cache.writeJson(LocalCache.catalogKey, snapshot.toJson());
    return snapshot;
  }
}
