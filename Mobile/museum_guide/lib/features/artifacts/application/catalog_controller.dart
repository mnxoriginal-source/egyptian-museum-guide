import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/catalog.dart';

@immutable
class CatalogState {
  const CatalogState({required this.snapshot, this.refreshing = false, this.lastError});

  final CatalogSnapshot snapshot;
  final bool refreshing;
  final Object? lastError;
}

/// Shows the cached/bundled catalog immediately, then refreshes from the API.
class CatalogController extends Notifier<CatalogState> {
  @override
  CatalogState build() {
    final repo = ref.watch(catalogRepositoryProvider);
    Future.microtask(refresh);
    return CatalogState(snapshot: repo.local(), refreshing: true);
  }

  Future<bool> refresh() async {
    final repo = ref.read(catalogRepositoryProvider);
    if (repo.remote == null) {
      state = CatalogState(snapshot: state.snapshot);
      return false;
    }
    state = CatalogState(snapshot: state.snapshot, refreshing: true);
    try {
      final snapshot = await repo.refresh();
      if (!ref.mounted) return false;
      state = CatalogState(snapshot: snapshot);
      return true;
    } on Object catch (e) {
      if (!ref.mounted) return false;
      state = CatalogState(snapshot: state.snapshot, lastError: e);
      return false;
    }
  }
}

final catalogControllerProvider = NotifierProvider<CatalogController, CatalogState>(CatalogController.new);

/// Convenience: the current snapshot.
final catalogProvider = Provider<CatalogSnapshot>((ref) => ref.watch(catalogControllerProvider).snapshot);
