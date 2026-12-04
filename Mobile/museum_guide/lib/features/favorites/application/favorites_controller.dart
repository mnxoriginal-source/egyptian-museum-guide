import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/models/visit_models.dart';
import '../../access/application/access_controller.dart';
import '../data/favorites_repository.dart';

@immutable
class FavoritesState {
  const FavoritesState({this.ids = const {}, this.pending = 0, this.syncing = false, this.synced = false});

  final Set<String> ids;
  final int pending;
  final bool syncing;

  /// True after at least one successful round-trip with the server.
  final bool synced;

  bool contains(String id) => ids.contains(id);
}

final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  return FavoritesRepository(
    cache: ref.watch(localCacheProvider),
    remote: config.isBackendConfigured ? ApiFavoritesRemote(ref.watch(apiClientProvider)) : null,
  );
});

/// The visit token that owns server-side visitor data (null in dev preview / no visit).
String? ownerToken(AccessSession? session) => session == null || session.isDevPreview ? null : session.token;

String? visitOwner(Ref ref) => ownerToken(ref.read(accessControllerProvider).session);

class FavoritesController extends Notifier<FavoritesState> {
  FavoritesRepository get _repo => ref.read(favoritesRepositoryProvider);

  @override
  FavoritesState build() {
    final repo = ref.watch(favoritesRepositoryProvider);
    // Sync again whenever connectivity returns, or a new visit starts.
    ref.listen(connectivityProvider, (prev, next) {
      if (next.value == true && prev?.value != true) sync();
    });
    ref.listen(accessControllerProvider.select((a) => a.session?.token), (_, _) => sync());
    Future.microtask(sync);
    return FavoritesState(ids: repo.local(), pending: repo.queue().length);
  }

  Future<void> toggle(String artifactId) async {
    final ids = await _repo.toggle(artifactId);
    state = FavoritesState(ids: ids, pending: _repo.queue().length, synced: state.synced);
    await sync();
  }

  Future<void> sync() async {
    final owner = visitOwner(ref);
    if (owner == null || _repo.remote == null) return;
    state = FavoritesState(ids: state.ids, pending: state.pending, syncing: true, synced: state.synced);
    try {
      final ids = await _repo.sync(owner);
      if (!ref.mounted) return;
      state = FavoritesState(ids: ids, pending: _repo.queue().length, synced: true);
    } on Object catch (e) {
      debugPrint('favorites sync failed: $e');
      if (!ref.mounted) return;
      state = FavoritesState(ids: _repo.local(), pending: _repo.queue().length, synced: state.synced);
    }
  }
}

final favoritesProvider = NotifierProvider<FavoritesController, FavoritesState>(FavoritesController.new);
