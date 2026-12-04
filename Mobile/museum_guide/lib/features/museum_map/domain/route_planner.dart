import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../../../shared/models/museum_map.dart';

@immutable
class HallRoute {
  const HallRoute({required this.hallIds, this.distanceM});

  final List<String> hallIds;

  /// Only set when every segment has a staff-recorded distance.
  final double? distanceM;

  int get stops => hallIds.length;
}

/// Shortest path over **verified** hall connections only. Unverified paths are
/// never used, so the app never presents a route the museum has not confirmed.
///
/// Edge weight is the recorded distance when every verified edge has one;
/// otherwise each hop counts as 1 and no distance is reported.
HallRoute? findHallRoute(
  MuseumMapData map,
  String fromHallId,
  String toHallId, {
  bool stepFreeOnly = false,
}) {
  if (map.hall(fromHallId) == null || map.hall(toHallId) == null) return null;
  if (fromHallId == toHallId) return HallRoute(hallIds: [fromHallId], distanceM: 0);

  bool usable(HallConnection c) {
    if (!c.verified) return false;
    if (!stepFreeOnly) return true;
    return c.wheelchairAccessible && c.connectionType != 'stairs' && c.connectionType != 'escalator';
  }

  final edges = map.connections.where(usable).toList();
  final weighted = edges.isNotEmpty && edges.every((c) => c.distanceM != null);
  final adjacency = <String, List<(String, HallConnection)>>{};
  for (final c in edges) {
    adjacency.putIfAbsent(c.fromHallId, () => []).add((c.toHallId, c));
    if (c.bidirectional) adjacency.putIfAbsent(c.toHallId, () => []).add((c.fromHallId, c));
  }

  final dist = <String, double>{fromHallId: 0};
  final prev = <String, (String, HallConnection)>{};
  final queue = PriorityQueue<(String, double)>((a, b) => a.$2.compareTo(b.$2))..add((fromHallId, 0));
  final done = <String>{};
  while (queue.isNotEmpty) {
    final (node, d) = queue.removeFirst();
    if (!done.add(node)) continue;
    if (node == toHallId) break;
    for (final (next, edge) in adjacency[node] ?? const <(String, HallConnection)>[]) {
      final nd = d + (weighted ? edge.distanceM! : 1);
      if (nd < (dist[next] ?? double.infinity)) {
        dist[next] = nd;
        prev[next] = (node, edge);
        queue.add((next, nd));
      }
    }
  }
  if (!dist.containsKey(toHallId)) return null;

  final path = <String>[toHallId];
  var total = 0.0;
  var allMeasured = true;
  var cursor = toHallId;
  while (cursor != fromHallId) {
    final (from, edge) = prev[cursor]!;
    if (edge.distanceM == null) {
      allMeasured = false;
    } else {
      total += edge.distanceM!;
    }
    path.add(from);
    cursor = from;
  }
  return HallRoute(hallIds: path.reversed.toList(), distanceM: allMeasured ? total : null);
}
