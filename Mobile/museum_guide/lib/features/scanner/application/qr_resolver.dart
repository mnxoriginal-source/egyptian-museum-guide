import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../access/application/access_controller.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/domain/catalog.dart';
import '../../museum_map/application/map_controller.dart';
import '../domain/qr_payload.dart';

sealed class QrResolution {
  const QrResolution();
}

class ResolvedArtifact extends QrResolution {
  const ResolvedArtifact(this.artifactId);
  final String artifactId;
}

class ResolvedHall extends QrResolution {
  const ResolvedHall(this.hallId);
  final String hallId;
}

class QrUnresolved extends QrResolution {
  const QrUnresolved(this.failure);
  final FailureCode failure;
}

/// Resolves a scanned payload: locally against the cached catalog first (works
/// offline), then through POST /api/qr/resolve for label codes and
/// artifacts added since the last sync.
class QrResolver {
  QrResolver(this.ref);
  final Ref ref;

  Future<QrResolution> resolve(String? raw) async {
    final target = parseQrPayload(raw);
    if (target == null) return const QrUnresolved(FailureCode.qrUnrecognized);
    final CatalogSnapshot catalog = ref.read(catalogProvider);
    final map = ref.read(mapControllerProvider).data;

    switch (target) {
      case ArtifactQr(:final id):
        if (catalog.byId(id) != null) return ResolvedArtifact(id);
      case HallQr(:final id):
        if (map.hall(id) != null) return ResolvedHall(id);
      case LabelQr(:final code):
        final a = catalog.byQrCode(code);
        if (a != null) return ResolvedArtifact(a.id);
        for (final h in map.halls) {
          if (h.qrCode?.toUpperCase() == code) return ResolvedHall(h.id);
        }
    }

    final session = ref.read(accessControllerProvider).session;
    if (session == null || session.isDevPreview) return const QrUnresolved(FailureCode.notFound);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.post('/api/qr/resolve', body: {'payload': raw}, session: session.token);
      if (res.status == 401) {
        final failure = AppFailure.fromServer(res.map['error'] as String?, httpStatus: 401);
        await ref.read(accessControllerProvider.notifier).handleServerRejection(failure);
        return QrUnresolved(failure.code);
      }
      if (res.map['status'] != 'found') {
        return QrUnresolved(res.status == 422 ? FailureCode.qrUnrecognized : FailureCode.notFound);
      }
      if (res.map['kind'] == 'hall') {
        await ref.read(mapControllerProvider.notifier).refresh();
        return ResolvedHall((res.map['hall'] as Map)['id'] as String);
      }
      final id = (res.map['artifact'] as Map)['id'] as String;
      if (catalog.byId(id) == null) await ref.read(catalogControllerProvider.notifier).refresh();
      return ResolvedArtifact(id);
    } on AppFailure catch (f) {
      return QrUnresolved(f.code == FailureCode.network || f.code == FailureCode.timeout ? FailureCode.notFound : f.code);
    }
  }
}

final qrResolverProvider = Provider<QrResolver>(QrResolver.new);
