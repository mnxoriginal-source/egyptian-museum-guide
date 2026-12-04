import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/storage/local_cache.dart';
import '../../../shared/models/museum_map.dart';

@immutable
class MapState {
  const MapState({this.data = const MuseumMapData(), this.loading = false, this.currentHallId, this.error});

  final MuseumMapData data;
  final bool loading;

  /// Set only after the visitor scanned a hall QR label (location confirmation).
  final String? currentHallId;
  final Object? error;

  MapState copyWith({MuseumMapData? data, bool? loading, String? currentHallId, Object? error, bool clearError = false}) => MapState(
        data: data ?? this.data,
        loading: loading ?? this.loading,
        currentHallId: currentHallId ?? this.currentHallId,
        error: clearError ? null : (error ?? this.error),
      );
}

class MapController extends Notifier<MapState> {
  @override
  MapState build() {
    final cached = ref.watch(localCacheProvider).readJson(LocalCache.mapKey);
    Future.microtask(refresh);
    return MapState(data: cached == null ? const MuseumMapData() : MuseumMapData.fromJson(cached), loading: true);
  }

  Future<void> refresh() async {
    if (!ref.read(appConfigProvider).isBackendConfigured) {
      state = state.copyWith(loading: false);
      return;
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.ok(api.get('/api/map'));
      final data = MuseumMapData.fromJson(res.map);
      await ref.read(localCacheProvider).writeJson(LocalCache.mapKey, data.toJson());
      if (!ref.mounted) return;
      state = state.copyWith(data: data, loading: false);
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, error: e);
    }
  }

  void confirmHall(String hallId) => state = state.copyWith(currentHallId: hallId);
}

final mapControllerProvider = NotifierProvider<MapController, MapState>(MapController.new);
