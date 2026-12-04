import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/local_cache.dart';
import '../../../shared/models/visit_models.dart';
import '../../achievements/domain/achievements.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../favorites/application/favorites_controller.dart' show visitOwner;
import '../../museum_map/application/map_controller.dart';
import '../domain/journey_planner.dart';

@immutable
class ProgressState {
  const ProgressState({
    this.visited = const {},
    this.recent = const [],
    this.journey,
    this.journeysCompleted = 0,
    this.newlyUnlocked = const [],
  });

  final Set<String> visited;

  /// Most recent first.
  final List<String> recent;
  final Journey? journey;
  final int journeysCompleted;

  /// Achievements unlocked by the last action, for a one-off celebration.
  final List<String> newlyUnlocked;

  ProgressState copyWith({Set<String>? visited, List<String>? recent, Journey? journey, bool clearJourney = false, int? journeysCompleted, List<String>? newlyUnlocked}) =>
      ProgressState(
        visited: visited ?? this.visited,
        recent: recent ?? this.recent,
        journey: clearJourney ? null : (journey ?? this.journey),
        journeysCompleted: journeysCompleted ?? this.journeysCompleted,
        newlyUnlocked: newlyUnlocked ?? const [],
      );
}

/// Visited artifacts, recently viewed, the active journey and achievements.
/// Local-first; mirrored to the API (/api/me/progress, /api/me/journeys) under the
/// current visit session.
class ProgressController extends Notifier<ProgressState> {
  LocalCache get _cache => ref.read(localCacheProvider);
  ApiClient? get _api => ref.read(appConfigProvider).isBackendConfigured ? ref.read(apiClientProvider) : null;
  String? get _owner => visitOwner(ref);

  @override
  ProgressState build() {
    final cache = ref.watch(localCacheProvider);
    final journeyJson = cache.readJson(LocalCache.journeyKey);
    Future.microtask(_pullRemote);
    return ProgressState(
      visited: cache.readList(LocalCache.visitedKey).toSet(),
      recent: cache.readList(LocalCache.recentKey),
      journey: journeyJson == null ? null : Journey.fromJson(journeyJson),
      journeysCompleted: cache.readInt(LocalCache.journeysCompletedKey),
    );
  }

  Set<String> _unlocked(ProgressState s) => evaluateAchievements(
        visitedIds: s.visited,
        catalog: ref.read(catalogProvider).artifacts,
        journeysCompleted: s.journeysCompleted,
      );

  Future<void> _pullRemote() async {
    final api = _api, owner = _owner;
    if (api == null || owner == null) return;
    try {
      final res = await api.ok(api.get('/api/me/progress', session: owner));
      final remote = {for (final id in (res.map['artifact_ids'] as List? ?? const [])) id as String};
      for (final id in state.visited.difference(remote)) {
        await api.put('/api/me/progress/${Uri.encodeComponent(id)}', session: owner);
      }
      if (!ref.mounted) return;
      final merged = {...state.visited, ...remote};
      await _cache.writeList(LocalCache.visitedKey, merged.toList());
      state = state.copyWith(visited: merged);
    } on Object catch (e) {
      debugPrint('progress sync deferred: $e');
    }
  }

  Future<void> markVisited(String artifactId) async {
    final before = _unlocked(state);
    final recent = [artifactId, ...state.recent.where((id) => id != artifactId)].take(12).toList();
    final visited = {...state.visited, artifactId};
    var journey = state.journey;
    if (journey != null && !journey.isComplete && journey.artifactIds.contains(artifactId) && !journey.completedIds.contains(artifactId)) {
      journey = journey.copyWith(completedIds: [...journey.completedIds, artifactId]);
    }
    await _cache.writeList(LocalCache.recentKey, recent);
    await _cache.writeList(LocalCache.visitedKey, visited.toList());
    if (journey != null) await _cache.writeJson(LocalCache.journeyKey, journey.toJson());
    final next = state.copyWith(visited: visited, recent: recent, journey: journey);
    state = next.copyWith(newlyUnlocked: _unlocked(next).difference(before).toList());
    final api = _api, owner = _owner;
    if (api != null && owner != null) {
      try {
        await api.ok(api.put('/api/me/progress/${Uri.encodeComponent(artifactId)}', session: owner));
        if (journey != null) await _pushJourney(journey);
      } on Object catch (e) {
        debugPrint('progress push deferred: $e');
      }
    }
  }

  Future<void> startJourney(Journey journey) async {
    await _cache.writeJson(LocalCache.journeyKey, journey.toJson());
    state = state.copyWith(journey: journey);
    await _pushJourney(journey);
  }

  Future<void> completeJourney() async {
    final journey = state.journey;
    if (journey == null) return;
    final before = _unlocked(state);
    final done = journey.copyWith(completedAt: DateTime.now());
    final count = state.journeysCompleted + 1;
    await _cache.writeInt(LocalCache.journeysCompletedKey, count);
    await _cache.remove(LocalCache.journeyKey);
    final next = state.copyWith(clearJourney: true, journeysCompleted: count);
    state = next.copyWith(newlyUnlocked: _unlocked(next).difference(before).toList());
    await _pushJourney(done);
  }

  Future<void> cancelJourney() async {
    await _cache.remove(LocalCache.journeyKey);
    state = state.copyWith(clearJourney: true);
  }

  Journey suggest({required int minutes, required Set<String> interests}) => planJourney(
        id: _uuid(),
        catalog: ref.read(catalogProvider).artifacts,
        minutes: minutes,
        interests: interests,
        visited: state.visited,
        map: ref.read(mapControllerProvider).data,
        now: DateTime.now(),
      );

  Journey custom(List<String> ids) {
    final catalog = ref.read(catalogProvider);
    return customJourney(
      id: _uuid(),
      picks: [for (final id in ids) ?catalog.byId(id)],
      map: ref.read(mapControllerProvider).data,
      now: DateTime.now(),
    );
  }

  Future<void> _pushJourney(Journey journey) async {
    final api = _api, owner = _owner;
    if (api == null || owner == null) return;
    try {
      await api.ok(api.put('/api/me/journeys/${journey.id}', session: owner, body: {
        'id': journey.id,
        'title': journey.isCustom ? 'custom' : 'suggested-${journey.durationMinutes}',
        'duration_minutes': max(10, journey.durationMinutes),
        'artifact_ids': journey.artifactIds,
        'interests': journey.interests,
        'completed_artifact_ids': journey.completedIds,
        'started_at': journey.startedAt?.toUtc().toIso8601String(),
        'completed_at': journey.completedAt?.toUtc().toIso8601String(),
      }));
    } on Object catch (e) {
      // Offline or no visit session: the journey stays on the device.
      debugPrint('journey push deferred: $e');
    }
  }
}

String _uuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

final progressProvider = NotifierProvider<ProgressController, ProgressState>(ProgressController.new);
