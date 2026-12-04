import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';

@immutable
class FavoriteOp {
  const FavoriteOp(this.artifactId, this.add, this.at);

  factory FavoriteOp.fromJson(Map<String, dynamic> j) =>
      FavoriteOp(j['id'] as String, j['add'] == true, DateTime.parse(j['at'] as String));

  final String artifactId;
  final bool add;
  final DateTime at;

  Map<String, dynamic> toJson() => {'id': artifactId, 'add': add, 'at': at.toUtc().toIso8601String()};
}

/// Server copy of the favorites. `owner` is the visit-session token.
abstract class FavoritesRemote {
  Future<Set<String>> fetch(String owner);
  Future<void> add(String owner, String artifactId);
  Future<void> remove(String owner, String artifactId);
}

class ApiFavoritesRemote implements FavoritesRemote {
  ApiFavoritesRemote(this._api);
  final ApiClient _api;

  @override
  Future<Set<String>> fetch(String owner) async {
    final res = await _api.ok(_api.get('/api/me/favorites', session: owner));
    return {for (final id in (res.map['artifact_ids'] as List? ?? const [])) id as String};
  }

  @override
  Future<void> add(String owner, String artifactId) =>
      _api.ok(_api.put('/api/me/favorites/${Uri.encodeComponent(artifactId)}', session: owner));

  @override
  Future<void> remove(String owner, String artifactId) =>
      _api.ok(_api.delete('/api/me/favorites/${Uri.encodeComponent(artifactId)}', session: owner));
}

/// Offline-first favorites.
///
/// Every toggle is applied locally at once and appended to a queue. [sync]
/// replays the queue against the API, then merges with the server set.
/// Conflict rule: a queued local change for an artifact wins over the server
/// state for that artifact (it is newer by definition); everything else comes
/// from the server.
class FavoritesRepository {
  FavoritesRepository({required this.cache, this.remote, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final LocalCache cache;
  final FavoritesRemote? remote;
  final DateTime Function() _clock;

  Set<String> local() => cache.readList(LocalCache.favoritesKey).toSet();

  List<FavoriteOp> queue() {
    final json = cache.readJson(LocalCache.favoritesQueueKey);
    final list = (json?['ops'] as List?) ?? const [];
    return list.whereType<Map<String, dynamic>>().map(FavoriteOp.fromJson).toList();
  }

  Future<Set<String>> toggle(String artifactId) async {
    final current = local();
    final add = !current.contains(artifactId);
    add ? current.add(artifactId) : current.remove(artifactId);
    await cache.writeList(LocalCache.favoritesKey, current.toList());
    final ops = queue()
      ..removeWhere((o) => o.artifactId == artifactId)
      ..add(FavoriteOp(artifactId, add, _clock()));
    await _writeQueue(ops);
    return current;
  }

  /// Returns the reconciled set. Leaves failed ops queued for the next attempt.
  Future<Set<String>> sync(String? owner) async {
    final api = remote;
    if (api == null || owner == null) return local();
    final pending = <FavoriteOp>[];
    for (final op in queue()) {
      try {
        op.add ? await api.add(owner, op.artifactId) : await api.remove(owner, op.artifactId);
      } on Object catch (e) {
        debugPrint('favorite sync deferred: $e');
        pending.add(op);
      }
    }
    await _writeQueue(pending);
    final server = await api.fetch(owner);
    for (final op in pending) {
      op.add ? server.add(op.artifactId) : server.remove(op.artifactId);
    }
    await cache.writeList(LocalCache.favoritesKey, server.toList());
    return server;
  }

  Future<void> _writeQueue(List<FavoriteOp> ops) =>
      cache.writeJson(LocalCache.favoritesQueueKey, {'ops': ops.map((o) => o.toJson()).toList()});

  @visibleForTesting
  String debugDump() => jsonEncode({'local': local().toList(), 'queue': queue().map((o) => o.toJson()).toList()});
}
