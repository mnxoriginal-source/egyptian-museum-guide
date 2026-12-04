import 'dart:convert';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_store.dart';
import '../../../shared/models/visit_models.dart';

/// Visitor-typed code normalisation. Mirrors `AccessCodes.Normalize` in the API
/// so obviously malformed input is rejected before a network call.
class AccessCodeFormat {
  static const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const length = 10;

  static String? normalize(String raw) {
    final cleaned = raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (cleaned.length != length) return null;
    for (final ch in cleaned.split('')) {
      if (!alphabet.contains(ch)) return null;
    }
    return cleaned;
  }
}

enum SessionCheck { active, expired, revoked, invalid, offline }

/// Server-side museum entry (Backend/MuseumGuide_API, /api/access). The app never decides on its own that a visitor
/// may enter: it stores the opaque token the server issued and asks the server
/// to validate it. Offline, the server-issued expiry is honoured as a grace
/// period, but every protected backend call re-validates the token.
class AccessRepository {
  AccessRepository({
    required this.client,
    required this.store,
    required this.config,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const storageKey = 'museum_access_session.v1';

  final ApiClient client;
  final SecureStore store;
  final AppConfig config;
  final DateTime Function() _clock;

  Future<AccessSession?> readStored() async {
    final raw = await store.read(storageKey);
    if (raw == null) return null;
    try {
      final session = AccessSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (session.isDevPreview && !config.devPreviewEnabled) {
        await clear();
        return null;
      }
      return session;
    } on Object {
      await clear();
      return null;
    }
  }

  Future<AccessSession> redeem(String rawCode) async {
    final code = AccessCodeFormat.normalize(rawCode);
    if (code == null) throw const AppFailure(FailureCode.invalidCode);
    final res = await client.post('/api/access/redeem', body: {'code': code});
    final status = res.map['status'] as String?;
    if (status != 'authorized') {
      throw AppFailure.fromServer(status ?? res.map['error'] as String?, httpStatus: res.status);
    }
    final token = res.map['session_token'];
    final expires = DateTime.tryParse('${res.map['expires_at']}');
    if (token is! String || token.length < 32 || expires == null) {
      throw const AppFailure(FailureCode.unknown, 'malformed_redeem_response');
    }
    final session = AccessSession(token: token, sessionId: res.map['session_id'] as String?, expiresAt: expires);
    await store.write(storageKey, jsonEncode(session.toJson()));
    return session;
  }

  /// Dev-only bypass, available in debug builds when DEV_PREVIEW_ACCESS=true.
  Future<AccessSession> startDevPreview() async {
    if (!config.devPreviewEnabled) throw const AppFailure(FailureCode.forbidden);
    final session = AccessSession(
      token: 'dev-preview-${'0' * 32}',
      expiresAt: _clock().add(const Duration(hours: 8)),
      isDevPreview: true,
    );
    await store.write(storageKey, jsonEncode(session.toJson()));
    return session;
  }

  Future<SessionCheck> validate(AccessSession session) async {
    if (session.isExpiredAt(_clock())) return SessionCheck.expired;
    if (session.isDevPreview) return SessionCheck.active;
    try {
      final res = await client.get('/api/access/session', session: session.token);
      switch (res.map['status']) {
        case 'active':
          return SessionCheck.active;
        case 'expired':
          return SessionCheck.expired;
        case 'revoked':
          return SessionCheck.revoked;
        default:
          return SessionCheck.invalid;
      }
    } on AppFailure catch (f) {
      if (f.code == FailureCode.network || f.code == FailureCode.timeout) return SessionCheck.offline;
      rethrow;
    }
  }

  Future<void> end(AccessSession session) async {
    try {
      if (!session.isDevPreview) {
        await client.post('/api/access/end', session: session.token);
      }
    } on AppFailure {
      // Ending locally still removes access on this device; the server session
      // expires on its own schedule.
    } finally {
      await clear();
    }
  }

  Future<void> clear() => store.delete(storageKey);
}
