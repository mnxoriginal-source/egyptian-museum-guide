import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/network/api_client.dart';

/// Admin data access through the API's /api/admin endpoints.
///
/// Staff-level actions (codes, activity, statistics, donations, announcements) and
/// admin-only actions (content, map, staff accounts) are all enforced by the API's
/// role policies; this class just calls them with the signed-in staff token.
class AdminRepository {
  AdminRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _get(String path) async => (await _api.ok(_api.get(path, staff: true))).map;
  Future<List<Map<String, dynamic>>> _getList(String path) async =>
      (await _api.ok(_api.get(path, staff: true))).list.whereType<Map<String, dynamic>>().toList();
  Future<ApiResponse> _put(String path, Object body) => _api.ok(_api.put(path, body: body, staff: true));
  Future<ApiResponse> _post(String path, [Object? body]) => _api.ok(_api.post(path, body: body, staff: true));
  Future<ApiResponse> _delete(String path) => _api.ok(_api.delete(path, staff: true));
  static String _seg(String s) => Uri.encodeComponent(s);

  /// Splits the "id" out of an editor row; the rest is the request body.
  static (String, Map<String, dynamic>) _split(Map<String, dynamic> row) =>
      (row['id'] as String, Map<String, dynamic>.of(row)..remove('id'));

  // ---- Staff: codes, activity, stats --------------------------------------------------
  Future<Map<String, dynamic>> stats() => _get('/api/admin/stats');

  Future<({List<({String? id, String code})> codes, DateTime expiresAt, int sessionMinutes})> generateCodes({
    required int count,
    required int validHours,
    required int sessionMinutes,
    String label = '',
  }) async {
    final data = (await _post('/api/admin/codes', {'count': count, 'valid_hours': validHours, 'session_minutes': sessionMinutes, 'label': label})).map;
    return (
      codes: [for (final c in (data['codes'] as List)) (id: (c as Map)['id'] as String?, code: c['code'] as String)],
      expiresAt: DateTime.parse(data['expires_at'] as String),
      sessionMinutes: (data['session_minutes'] as num).toInt(),
    );
  }

  Future<List<Map<String, dynamic>>> listCodes() async =>
      List<Map<String, dynamic>>.from(((await _get('/api/admin/codes?limit=200'))['codes'] as List).whereType<Map<String, dynamic>>());

  Future<void> revokeCode(String id) => _post('/api/admin/codes/${_seg(id)}/revoke');

  Future<void> revokeSession(String id) => _post('/api/admin/sessions/${_seg(id)}/revoke');

  Future<List<Map<String, dynamic>>> activity() async =>
      List<Map<String, dynamic>>.from(((await _get('/api/admin/activity?limit=200'))['events'] as List).whereType<Map<String, dynamic>>());

  // ---- Admin: staff accounts ----------------------------------------------------------
  Future<List<Map<String, dynamic>>> listStaff() async =>
      List<Map<String, dynamic>>.from(((await _get('/api/admin/staff'))['staff'] as List).whereType<Map<String, dynamic>>());

  /// Creates the account if the email is new (with [password]); otherwise grants the role.
  Future<String> createOrGrantStaff({required String email, required String password, required String role, String fullName = ''}) async =>
      (await _post('/api/admin/staff', {'email': email, 'password': password, 'role': role, 'full_name': fullName})).map['status'] as String;

  Future<void> revokeRole({required String userId, required String role}) => _delete('/api/admin/staff/${_seg(userId)}/roles/${_seg(role)}');

  // ---- Admin: catalog content ---------------------------------------------------------
  Future<void> saveArtifact(Map<String, dynamic> row) {
    final (id, body) = _split(row);
    return _put('/api/admin/artifacts/${_seg(id)}', body);
  }

  Future<void> deleteArtifact(String id) => _delete('/api/admin/artifacts/${_seg(id)}');

  Future<void> saveCategory(Map<String, dynamic> row) {
    final (id, body) = _split(row);
    return _put('/api/admin/categories/${_seg(id)}', body);
  }

  Future<void> saveLocation({required String artifactId, String? hallId, required bool verified}) =>
      _put('/api/admin/artifacts/${_seg(artifactId)}/location', {'hall_id': hallId, 'verified': verified});

  Future<void> saveTranscript({required String artifactId, required String language, required String transcript}) =>
      _put('/api/admin/artifacts/${_seg(artifactId)}/transcripts/$language', {'transcript': transcript});

  /// kind: image | audio_ar | audio_en | model. Returns the stored file's public path.
  Future<String> uploadArtifactFile({required String artifactId, required String kind, required List<int> bytes, required String filename}) async {
    final res = await _api.ok(_api.upload('/api/admin/artifacts/${_seg(artifactId)}/files/$kind', bytes: bytes, filename: filename));
    return res.map['url'] as String;
  }

  // ---- Admin: map --------------------------------------------------------------------
  Future<void> saveFloor(Map<String, dynamic> row) {
    final (id, body) = _split(row);
    return _put('/api/admin/floors/${_seg(id)}', body);
  }

  Future<void> deleteFloor(String id) => _delete('/api/admin/floors/${_seg(id)}');

  Future<void> saveHall(Map<String, dynamic> row) {
    final (id, body) = _split(row);
    return _put('/api/admin/halls/${_seg(id)}', body);
  }

  Future<void> deleteHall(String id) => _delete('/api/admin/halls/${_seg(id)}');

  Future<void> saveConnection(Map<String, dynamic> row) => _put('/api/admin/connections', {'bidirectional': true, ...row});

  Future<void> deleteConnection(String from, String to) => _delete('/api/admin/connections/${_seg(from)}/${_seg(to)}');

  // ---- Staff: donations & announcements -------------------------------------------------
  Future<List<Map<String, dynamic>>> donations() => _getList('/api/admin/donations');

  Future<List<Map<String, dynamic>>> notifications() => _getList('/api/admin/notifications');

  Future<void> saveNotification(Map<String, dynamic> row) {
    final id = row['id'] as String?;
    final body = Map<String, dynamic>.of(row)..remove('id');
    return id == null ? _post('/api/admin/notifications', body) : _put('/api/admin/notifications/${_seg(id)}', body);
  }

  Future<void> deleteNotification(String id) => _delete('/api/admin/notifications/${_seg(id)}');
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.watch(apiClientProvider)));
