import 'package:flutter/foundation.dart';

import '../../app/localization/app_strings.dart';

enum VerificationStatus {
  verified,
  unverified,
  illustrative;

  static VerificationStatus parse(Object? value, {bool isDemo = true}) {
    switch (value) {
      case 'verified':
        return VerificationStatus.verified;
      case 'illustrative':
        return VerificationStatus.illustrative;
      case 'unverified':
        return VerificationStatus.unverified;
    }
    // Rows from before the verification column existed: demo rows are unverified.
    return isDemo ? VerificationStatus.unverified : VerificationStatus.verified;
  }
}

String _s(Object? v, [String fallback = '']) => v is String ? v : fallback;
String? _opt(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

@immutable
class AudioGuide {
  const AudioGuide({
    required this.language,
    this.audioUrl,
    this.transcript = '',
    this.verified = false,
    this.durationSeconds,
  });

  factory AudioGuide.fromJson(Map<String, dynamic> j) => AudioGuide(
        language: AppLocale.fromCode(_s(j['language'])),
        audioUrl: _opt(j['audio_url']),
        transcript: _s(j['transcript']),
        verified: j['verified'] == true,
        durationSeconds: j['duration_seconds'] is int ? j['duration_seconds'] as int : null,
      );

  final AppLocale language;
  final String? audioUrl;
  final String transcript;
  final bool verified;
  final int? durationSeconds;

  bool get hasRecording => audioUrl != null;

  Map<String, dynamic> toJson() => {
        'language': language.code,
        'audio_url': audioUrl,
        'transcript': transcript,
        'verified': verified,
        'duration_seconds': durationSeconds,
      };
}

@immutable
class Artifact {
  const Artifact({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.categoryId,
    this.periodEn = '',
    this.periodAr = '',
    this.summaryEn = '',
    this.summaryAr = '',
    this.descriptionEn = '',
    this.descriptionAr = '',
    this.discoveryEn = '',
    this.discoveryAr = '',
    this.locationEn = '',
    this.locationAr = '',
    this.imageUrl,
    this.assetImage,
    this.imageIsIllustrative = false,
    this.sourceUrl,
    this.verification = VerificationStatus.unverified,
    this.isDemo = true,
    this.qrCode,
    this.featured = false,
    this.sortOrder = 0,
    this.hallId,
    this.locationVerified = false,
    this.modelUrl,
    this.audioGuides = const [],
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final String categoryId;
  final String periodEn;
  final String periodAr;
  final String summaryEn;
  final String summaryAr;
  final String descriptionEn;
  final String descriptionAr;
  final String discoveryEn;
  final String discoveryAr;
  final String locationEn;
  final String locationAr;

  /// Remote image (uploaded through the admin area, or a URL recorded by staff).
  final String? imageUrl;

  /// Bundled image used offline / when no remote image is set.
  final String? assetImage;

  /// True for the bundled preview renderings, which are not museum photographs.
  final bool imageIsIllustrative;
  final String? sourceUrl;
  final VerificationStatus verification;
  final bool isDemo;
  final String? qrCode;
  final bool featured;
  final int sortOrder;

  /// Hall from `artifact_locations`, if recorded.
  final String? hallId;

  /// Whether staff verified the hall assignment. Unverified locations are labelled.
  final bool locationVerified;

  /// GLB/glTF model from `artifact_media` (media_type = 'model'). Null = no real model.
  final String? modelUrl;
  final List<AudioGuide> audioGuides;

  String name(AppStrings s) => s.pick(nameEn, nameAr);
  String otherName(AppStrings s) => s.isAr ? nameEn : nameAr;
  String period(AppStrings s) => s.pick(periodEn, periodAr);
  String summary(AppStrings s) => s.pick(summaryEn, summaryAr);
  String description(AppStrings s) => s.pick(descriptionEn, descriptionAr);
  String discovery(AppStrings s) => s.pick(discoveryEn, discoveryAr);
  String location(AppStrings s) => s.pick(locationEn, locationAr);

  bool get has3dModel => modelUrl != null;

  AudioGuide? audioFor(AppLocale locale) {
    for (final g in audioGuides) {
      if (g.language == locale) return g;
    }
    return null;
  }

  /// Text searched by the catalog search (both languages, case-folded).
  String get searchText => [
        id, nameEn, nameAr, summaryEn, summaryAr, periodEn, periodAr, categoryId, qrCode ?? '',
      ].join(' ').toLowerCase();

  factory Artifact.fromRow(Map<String, dynamic> r) {
    final isDemo = r['is_demo'] != false;
    return Artifact(
      id: _s(r['id']),
      nameEn: _s(r['name_en']),
      nameAr: _s(r['name_ar']),
      categoryId: _s(r['category_id']),
      periodEn: _s(r['period_en']),
      periodAr: _s(r['period_ar']),
      summaryEn: _s(r['summary_en']),
      summaryAr: _s(r['summary_ar']),
      descriptionEn: _s(r['description_en']),
      descriptionAr: _s(r['description_ar']),
      discoveryEn: _s(r['discovery_en']),
      discoveryAr: _s(r['discovery_ar']),
      locationEn: _s(r['location_en']),
      locationAr: _s(r['location_ar']),
      imageUrl: _opt(r['image_url']),
      assetImage: _opt(r['asset_image']),
      imageIsIllustrative: r['image_is_illustrative'] == true,
      sourceUrl: _opt(r['source_url']),
      verification: VerificationStatus.parse(r['verification_status'], isDemo: isDemo),
      isDemo: isDemo,
      qrCode: _opt(r['qr_code']),
      featured: r['featured'] == true,
      sortOrder: r['sort_order'] is int ? r['sort_order'] as int : 0,
      hallId: _opt(r['hall_id']),
      locationVerified: r['location_verified'] == true,
      modelUrl: _opt(r['model_url']),
      audioGuides: (r['audio_guides'] is List)
          ? (r['audio_guides'] as List).whereType<Map<String, dynamic>>().map(AudioGuide.fromJson).toList()
          : const [],
    );
  }

  Map<String, dynamic> toRow() => {
        'id': id,
        'name_en': nameEn,
        'name_ar': nameAr,
        'category_id': categoryId,
        'period_en': periodEn,
        'period_ar': periodAr,
        'summary_en': summaryEn,
        'summary_ar': summaryAr,
        'description_en': descriptionEn,
        'description_ar': descriptionAr,
        'discovery_en': discoveryEn,
        'discovery_ar': discoveryAr,
        'location_en': locationEn,
        'location_ar': locationAr,
        'image_url': imageUrl,
        'asset_image': assetImage,
        'image_is_illustrative': imageIsIllustrative,
        'source_url': sourceUrl,
        'verification_status': verification.name,
        'is_demo': isDemo,
        'qr_code': qrCode,
        'featured': featured,
        'sort_order': sortOrder,
        'hall_id': hallId,
        'location_verified': locationVerified,
        'model_url': modelUrl,
        'audio_guides': audioGuides.map((g) => g.toJson()).toList(),
      };

  Artifact copyWith({
    String? imageUrl,
    String? assetImage,
    bool? imageIsIllustrative,
    String? sourceUrl,
    String? hallId,
    bool? locationVerified,
    String? modelUrl,
    List<AudioGuide>? audioGuides,
  }) =>
      Artifact.fromRow({
        ...toRow(),
        'image_url': ?imageUrl,
        'asset_image': ?assetImage,
        'image_is_illustrative': ?imageIsIllustrative,
        'source_url': ?sourceUrl,
        'hall_id': ?hallId,
        'location_verified': ?locationVerified,
        'model_url': ?modelUrl,
        if (audioGuides != null) 'audio_guides': audioGuides.map((g) => g.toJson()).toList(),
      });
}

@immutable
class ArtifactCategory {
  const ArtifactCategory({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    this.descriptionEn = '',
    this.descriptionAr = '',
    this.sortOrder = 0,
  });

  factory ArtifactCategory.fromRow(Map<String, dynamic> r) => ArtifactCategory(
        id: _s(r['id']),
        nameEn: _s(r['name_en']),
        nameAr: _s(r['name_ar']),
        descriptionEn: _s(r['description_en']),
        descriptionAr: _s(r['description_ar']),
        sortOrder: r['sort_order'] is int ? r['sort_order'] as int : 0,
      );

  final String id;
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;
  final int sortOrder;

  String name(AppStrings s) => s.pick(nameEn, nameAr);
  String description(AppStrings s) => s.pick(descriptionEn, descriptionAr);

  Map<String, dynamic> toRow() => {
        'id': id,
        'name_en': nameEn,
        'name_ar': nameAr,
        'description_en': descriptionEn,
        'description_ar': descriptionAr,
        'sort_order': sortOrder,
      };
}
