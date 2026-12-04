import '../../../shared/models/artifact.dart';
import '../../../shared/models/museum_map.dart';
import '../../../shared/models/visit_models.dart';

const journeyPresets = [30, 60, 120];

/// About ten minutes per object, including moving between them.
int stopsForMinutes(int minutes) => (minutes / 10).round().clamp(1, 40);

/// Builds a suggested journey from the visitor's interests.
///
/// Ordering: when every chosen artifact has a staff-verified hall, stops are
/// grouped by floor and hall so the visitor does not double back (`routed`).
/// Otherwise catalog order is used and the UI says the order is not based on
/// verified locations. Unvisited artifacts are preferred.
Journey planJourney({
  required String id,
  required List<Artifact> catalog,
  required int minutes,
  required Set<String> interests,
  Set<String> visited = const {},
  MuseumMapData map = const MuseumMapData(),
  DateTime? now,
}) {
  final pool = catalog.where((a) => interests.isEmpty || interests.contains(a.categoryId)).toList();
  final unseen = pool.where((a) => !visited.contains(a.id));
  final seen = pool.where((a) => visited.contains(a.id));
  final chosen = [...unseen, ...seen].take(stopsForMinutes(minutes)).toList();
  final ordered = orderByLocation(chosen, map);
  return Journey(
    id: id,
    durationMinutes: minutes,
    artifactIds: ordered.artifacts.map((a) => a.id).toList(),
    interests: interests.toList()..sort(),
    startedAt: now,
    routed: ordered.routed,
  );
}

Journey customJourney({required String id, required List<Artifact> picks, MuseumMapData map = const MuseumMapData(), DateTime? now}) {
  final ordered = orderByLocation(picks, map);
  return Journey(
    id: id,
    durationMinutes: (picks.length * 10).clamp(10, 480),
    artifactIds: ordered.artifacts.map((a) => a.id).toList(),
    startedAt: now,
    isCustom: true,
    routed: ordered.routed,
  );
}

({List<Artifact> artifacts, bool routed}) orderByLocation(List<Artifact> artifacts, MuseumMapData map) {
  final allVerified = artifacts.isNotEmpty &&
      artifacts.every((a) => a.locationVerified && map.hall(a.hallId) != null);
  if (!allVerified) return (artifacts: artifacts, routed: false);
  final floorOrder = {for (final f in map.floors) f.id: f.sortOrder};
  int floorRank(Artifact a) => floorOrder[map.hall(a.hallId)!.floorId] ?? 1 << 20;
  double hallY(Artifact a) => map.hall(a.hallId)!.rect?.centerY ?? 0;
  double hallX(Artifact a) => map.hall(a.hallId)!.rect?.centerX ?? 0;
  final sorted = [...artifacts]..sort((a, b) {
      final f = floorRank(a).compareTo(floorRank(b));
      if (f != 0) return f;
      final y = hallY(a).compareTo(hallY(b));
      if (y != 0) return y;
      final x = hallX(a).compareTo(hallX(b));
      if (x != 0) return x;
      return a.hallId!.compareTo(b.hallId!);
    });
  return (artifacts: sorted, routed: true);
}
