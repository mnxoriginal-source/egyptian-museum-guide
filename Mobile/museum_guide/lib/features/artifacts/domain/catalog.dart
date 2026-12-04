import 'package:flutter/foundation.dart';

import '../../../shared/data/bundled_catalog.dart';
import '../../../shared/models/artifact.dart';

enum CatalogSource { remote, cache, bundled }

@immutable
class CatalogSnapshot {
  const CatalogSnapshot({
    required this.categories,
    required this.artifacts,
    required this.source,
    this.fetchedAt,
  });

  factory CatalogSnapshot.bundled() => CatalogSnapshot(
        categories: bundledCategories,
        artifacts: mergeCatalog(const RemoteCatalog()).artifacts,
        source: CatalogSource.bundled,
      );

  factory CatalogSnapshot.fromJson(Map<String, dynamic> j) => CatalogSnapshot(
        categories: ((j['categories'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(ArtifactCategory.fromRow).toList(),
        artifacts: ((j['artifacts'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(Artifact.fromRow).toList(),
        source: CatalogSource.cache,
        fetchedAt: j['fetched_at'] == null ? null : DateTime.tryParse(j['fetched_at'] as String),
      );

  final List<ArtifactCategory> categories;
  final List<Artifact> artifacts;
  final CatalogSource source;
  final DateTime? fetchedAt;

  Artifact? byId(String id) {
    for (final a in artifacts) {
      if (a.id == id) return a;
    }
    return null;
  }

  ArtifactCategory? category(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Artifact? byQrCode(String code) {
    final upper = code.toUpperCase();
    for (final a in artifacts) {
      if (a.qrCode?.toUpperCase() == upper) return a;
    }
    return null;
  }

  List<Artifact> inCategory(String id) => artifacts.where((a) => a.categoryId == id).toList();

  List<Artifact> get featured {
    final list = artifacts.where((a) => a.featured).toList();
    return list.isNotEmpty ? list : artifacts.take(3).toList();
  }

  /// Related = same category first, then same period wording, excluding itself.
  List<Artifact> relatedTo(Artifact artifact, {int limit = 4}) {
    final sameCategory = artifacts.where((a) => a.id != artifact.id && a.categoryId == artifact.categoryId);
    final era = artifact.periodEn.split('·').first.trim().toLowerCase();
    final samePeriod = artifacts.where((a) =>
        a.id != artifact.id &&
        a.categoryId != artifact.categoryId &&
        era.isNotEmpty &&
        a.periodEn.toLowerCase().startsWith(era));
    return [...sameCategory, ...samePeriod].take(limit).toList();
  }

  /// Distinct historical eras taken from the "Era · detail" period text.
  List<({String en, String ar, List<Artifact> artifacts})> get periods {
    final map = <String, ({String en, String ar, List<Artifact> artifacts})>{};
    for (final a in artifacts) {
      final en = a.periodEn.split('·').first.trim();
      if (en.isEmpty) continue;
      final ar = a.periodAr.split('·').first.trim();
      map.putIfAbsent(en, () => (en: en, ar: ar, artifacts: <Artifact>[])).artifacts.add(a);
    }
    return map.values.toList();
  }

  Map<String, dynamic> toJson() => {
        'categories': categories.map((c) => c.toRow()).toList(),
        'artifacts': artifacts.map((a) => a.toRow()).toList(),
        'fetched_at': fetchedAt?.toUtc().toIso8601String(),
      };
}

/// Raw rows fetched from the API.
@immutable
class RemoteCatalog {
  const RemoteCatalog({
    this.categories = const [],
    this.artifacts = const [],
    this.locations = const [],
    this.media = const [],
    this.audioGuides = const [],
  });

  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> artifacts;
  final List<Map<String, dynamic>> locations;
  final List<Map<String, dynamic>> media;
  final List<Map<String, dynamic>> audioGuides;
}

/// Merges database rows with the bundled catalog:
/// database text wins, bundled images and references fill gaps, database-only
/// artifacts are kept, and bundled-only artifacts are appended for offline use.
({List<ArtifactCategory> categories, List<Artifact> artifacts}) mergeCatalog(RemoteCatalog remote) {
  final categories = <String, ArtifactCategory>{for (final c in bundledCategories) c.id: c};
  for (final row in remote.categories) {
    final c = ArtifactCategory.fromRow(row);
    if (c.id.isEmpty) continue;
    final fallback = categories[c.id];
    categories[c.id] = ArtifactCategory(
      id: c.id,
      nameEn: c.nameEn,
      nameAr: c.nameAr,
      descriptionEn: c.descriptionEn,
      descriptionAr: c.descriptionAr,
      sortOrder: row.containsKey('sort_order') ? c.sortOrder : (fallback?.sortOrder ?? c.sortOrder),
    );
  }

  final locations = {for (final l in remote.locations) l['artifact_id'] as String?: l};
  final audioByArtifact = <String, List<AudioGuide>>{};
  for (final row in remote.audioGuides) {
    final id = row['artifact_id'] as String?;
    if (id == null) continue;
    audioByArtifact.putIfAbsent(id, () => []).add(AudioGuide.fromJson(row));
  }
  String? mediaUrl(String artifactId, String type) {
    String? unverified;
    for (final m in remote.media) {
      if (m['artifact_id'] != artifactId || m['media_type'] != type) continue;
      final url = m['url'] as String?;
      if (url == null || url.isEmpty) continue;
      if (m['verified'] == true) return url;
      unverified ??= url;
    }
    return unverified;
  }

  final bundledById = {for (final a in bundledArtifacts) a.id: a};
  final merged = <Artifact>[];
  for (final row in remote.artifacts) {
    final base = Artifact.fromRow(row);
    if (base.id.isEmpty || !categories.containsKey(base.categoryId)) continue;
    final fallback = bundledById[base.id];
    final location = locations[base.id];
    final remoteImage = base.imageUrl ?? mediaUrl(base.id, 'image');
    merged.add(Artifact.fromRow({
      ...base.toRow(),
      'image_url': remoteImage,
      'asset_image': remoteImage == null ? fallback?.assetImage : null,
      // A bundled image keeps its "illustrative" label; uploaded images are staff-supplied.
      'image_is_illustrative': remoteImage == null && (fallback?.imageIsIllustrative ?? false),
      'source_url': base.sourceUrl ?? fallback?.sourceUrl ?? defaultReferenceUrl,
      // Before the verification column exists, keep the bundled classification.
      'verification_status': row.containsKey('verification_status') ? base.verification.name : (fallback?.verification ?? base.verification).name,
      'featured': row.containsKey('featured') ? base.featured : (fallback?.featured ?? false),
      'sort_order': row.containsKey('sort_order') ? base.sortOrder : (fallback?.sortOrder ?? 1000),
      // The API embeds location, model and narration in each artifact row; separate
      // location/media/audio lists (older data sources) take precedence when present.
      'hall_id': location != null ? location['hall_id'] : base.hallId,
      'location_verified': location != null ? location['verified'] == true : base.locationVerified,
      'model_url': mediaUrl(base.id, 'model') ?? base.modelUrl,
      'audio_guides': (audioByArtifact[base.id] ?? base.audioGuides).map((g) => g.toJson()).toList(),
    }));
  }
  final ids = merged.map((a) => a.id).toSet();
  merged.addAll(bundledArtifacts.where((a) => !ids.contains(a.id)));
  merged.sort((a, b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
  });

  final sortedCategories = categories.values.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return (categories: sortedCategories, artifacts: merged);
}

/// Case- and diacritic-tolerant search over both languages.
List<Artifact> searchArtifacts(List<Artifact> artifacts, String query, {String? categoryId}) {
  final terms = normalizeForSearch(query).split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  return artifacts.where((a) {
    if (categoryId != null && a.categoryId != categoryId) return false;
    if (terms.isEmpty) return true;
    final haystack = normalizeForSearch(a.searchText);
    return terms.every(haystack.contains);
  }).toList();
}

/// Lowercases and folds Arabic letter variants and tashkeel so "أحمد" matches "احمد".
String normalizeForSearch(String input) {
  return input
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْٰـ]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
}
