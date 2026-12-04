import 'package:flutter/foundation.dart';

import '../../app/localization/app_strings.dart';

/// Server-issued museum visit session. The token is opaque; only its hash is stored server-side.
@immutable
class AccessSession {
  const AccessSession({
    required this.token,
    required this.expiresAt,
    this.sessionId,
    this.isDevPreview = false,
  });

  factory AccessSession.fromJson(Map<String, dynamic> j) => AccessSession(
        token: j['token'] as String,
        sessionId: j['session_id'] as String?,
        expiresAt: DateTime.parse(j['expires_at'] as String),
        isDevPreview: j['dev_preview'] == true,
      );

  final String token;
  final String? sessionId;
  final DateTime expiresAt;
  final bool isDevPreview;

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  Map<String, dynamic> toJson() => {
        'token': token,
        'session_id': sessionId,
        'expires_at': expiresAt.toUtc().toIso8601String(),
        'dev_preview': isDevPreview,
      };
}

@immutable
class Journey {
  const Journey({
    required this.id,
    required this.durationMinutes,
    required this.artifactIds,
    this.title = '',
    this.interests = const [],
    this.completedIds = const [],
    this.startedAt,
    this.completedAt,
    this.isCustom = false,
    this.routed = false,
  });

  factory Journey.fromJson(Map<String, dynamic> j) => Journey(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        durationMinutes: (j['duration_minutes'] as num).toInt(),
        artifactIds: List<String>.from((j['artifact_ids'] as List?) ?? const []),
        interests: List<String>.from((j['interests'] as List?) ?? const []),
        completedIds: List<String>.from((j['completed_artifact_ids'] as List?) ?? const []),
        startedAt: j['started_at'] == null ? null : DateTime.parse(j['started_at'] as String),
        completedAt: j['completed_at'] == null ? null : DateTime.parse(j['completed_at'] as String),
        isCustom: j['is_custom'] == true,
        routed: j['routed'] == true,
      );

  final String id;
  final String title;
  final int durationMinutes;
  final List<String> artifactIds;
  final List<String> interests;
  final List<String> completedIds;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final bool isCustom;

  /// True when the order came from recorded hall locations rather than catalog order.
  final bool routed;

  bool get isComplete => completedAt != null;
  int get currentIndex => artifactIds.indexWhere((id) => !completedIds.contains(id));
  String? get nextArtifactId {
    final i = currentIndex;
    return i < 0 ? null : artifactIds[i];
  }

  double get progress => artifactIds.isEmpty ? 0 : completedIds.where(artifactIds.contains).length / artifactIds.length;

  Journey copyWith({List<String>? completedIds, DateTime? completedAt, DateTime? startedAt}) => Journey(
        id: id,
        title: title,
        durationMinutes: durationMinutes,
        artifactIds: artifactIds,
        interests: interests,
        completedIds: completedIds ?? this.completedIds,
        startedAt: startedAt ?? this.startedAt,
        completedAt: completedAt ?? this.completedAt,
        isCustom: isCustom,
        routed: routed,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'duration_minutes': durationMinutes,
        'artifact_ids': artifactIds,
        'interests': interests,
        'completed_artifact_ids': completedIds,
        'started_at': startedAt?.toUtc().toIso8601String(),
        'completed_at': completedAt?.toUtc().toIso8601String(),
        'is_custom': isCustom,
        'routed': routed,
      };
}

enum DonationStatus {
  pending,
  confirmed,
  failed,
  refunded;

  static DonationStatus parse(Object? v) =>
      DonationStatus.values.firstWhere((s) => s.name == v, orElse: () => DonationStatus.pending);
}

@immutable
class Donation {
  const Donation({
    required this.id,
    required this.amountEgp,
    required this.purpose,
    required this.status,
    required this.createdAt,
    this.isSandbox = false,
    this.confirmedAt,
  });

  factory Donation.fromJson(Map<String, dynamic> j) => Donation(
        id: j['id'] as String,
        amountEgp: (j['amount_egp'] as num).toInt(),
        purpose: (j['purpose'] as String?) ?? 'heritage_preservation',
        status: DonationStatus.parse(j['payment_status']),
        isSandbox: j['is_sandbox'] == true,
        createdAt: DateTime.parse(j['created_at'] as String),
        confirmedAt: j['confirmed_at'] == null ? null : DateTime.parse(j['confirmed_at'] as String),
      );

  final String id;
  final int amountEgp;
  final String purpose;
  final DonationStatus status;
  final bool isSandbox;
  final DateTime createdAt;
  final DateTime? confirmedAt;
}

@immutable
class MuseumNotification {
  const MuseumNotification({
    required this.id,
    required this.titleEn,
    required this.titleAr,
    this.bodyEn = '',
    this.bodyAr = '',
    this.kind = 'announcement',
    this.artifactId,
    this.publishedAt,
    this.expiresAt,
  });

  factory MuseumNotification.fromRow(Map<String, dynamic> r) => MuseumNotification(
        id: r['id'] as String,
        titleEn: (r['title_en'] as String?) ?? '',
        titleAr: (r['title_ar'] as String?) ?? '',
        bodyEn: (r['body_en'] as String?) ?? '',
        bodyAr: (r['body_ar'] as String?) ?? '',
        kind: (r['kind'] as String?) ?? 'announcement',
        artifactId: r['artifact_id'] as String?,
        publishedAt: r['published_at'] == null ? null : DateTime.parse(r['published_at'] as String),
        expiresAt: r['expires_at'] == null ? null : DateTime.parse(r['expires_at'] as String),
      );

  final String id;
  final String titleEn;
  final String titleAr;
  final String bodyEn;
  final String bodyAr;
  final String kind;
  final String? artifactId;
  final DateTime? publishedAt;
  final DateTime? expiresAt;

  String title(AppStrings s) => s.pick(titleEn, titleAr);
  String body(AppStrings s) => s.pick(bodyEn, bodyAr);
}
