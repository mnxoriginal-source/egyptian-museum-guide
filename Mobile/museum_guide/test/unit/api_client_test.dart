import 'dart:convert';

import 'package:egyptian_museum_guide/core/errors/app_failure.dart';
import 'package:egyptian_museum_guide/core/network/api_client.dart';
import 'package:egyptian_museum_guide/features/admin/data/admin_repository.dart';
import 'package:egyptian_museum_guide/features/artifacts/data/catalog_repository.dart';
import 'package:egyptian_museum_guide/features/favorites/data/favorites_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/test_harness.dart' show testConfig;

({ApiClient api, List<http.BaseRequest> log}) client(Object? Function(http.Request req) respond, {String? staffToken}) {
  final log = <http.BaseRequest>[];
  final mock = MockClient((req) async {
    log.add(req);
    final body = respond(req);
    final status = body is Map && body['_http'] is int ? body['_http'] as int : 200;
    return http.Response(jsonEncode(body is Map ? (Map.of(body)..remove('_http')) : body), status, headers: {'content-type': 'application/json'});
  });
  return (api: ApiClient(config: testConfig, httpClient: mock, staffToken: () => staffToken), log: log);
}

void main() {
  test('visitor calls carry the visit token and no staff token', () async {
    final c = client((_) => {'artifact_ids': ['rosetta-stone']}, staffToken: 'staff-jwt');
    final remote = ApiFavoritesRemote(c.api);
    expect(await remote.fetch('visit-token'), {'rosetta-stone'});
    await remote.add('visit-token', 'narmer-palette');
    expect(c.log.map((r) => '${r.method} ${r.url.path}'), ['GET /api/me/favorites', 'PUT /api/me/favorites/narmer-palette']);
    expect(c.log.first.headers[ApiClient.sessionHeader], 'visit-token');
    expect(c.log.first.headers.containsKey('Authorization'), isFalse);
  });

  test('admin calls carry the staff token and route the id into the path', () async {
    final c = client((_) => {}, staffToken: 'staff-jwt');
    final repo = AdminRepository(c.api);
    await repo.saveArtifact({'id': 'new-stela', 'name_en': 'Stela'});
    final req = c.log.single as http.Request;
    expect('${req.method} ${req.url.path}', 'PUT /api/admin/artifacts/new-stela');
    expect(req.headers['Authorization'], 'Bearer staff-jwt');
    expect(jsonDecode(req.body), {'name_en': 'Stela'}, reason: 'the id travels in the URL, not the body');
  });

  test('admin uploads are multipart to the artifact file endpoint', () async {
    final c = client((_) => {'url': '/uploads/abc.png'}, staffToken: 'staff-jwt');
    final url = await AdminRepository(c.api).uploadArtifactFile(artifactId: 'rosetta-stone', kind: 'image', bytes: [1, 2, 3], filename: 'photo.png');
    expect(url, '/uploads/abc.png');
    expect(c.log.single.url.path, '/api/admin/artifacts/rosetta-stone/files/image');
    expect(c.log.single.headers['content-type'], startsWith('multipart/form-data'));
  });

  test('catalog media paths become absolute URLs', () async {
    final c = client((_) => {
          'categories': [],
          'artifacts': [
            {
              'id': 'x-stela', 'name_en': 'X', 'name_ar': 'س', 'category_id': 'tombs',
              'image_url': '/uploads/x.jpg', 'model_url': null,
              'audio_guides': [{'language': 'ar', 'audio_url': '/uploads/x.mp3', 'transcript': ''}],
            },
          ],
        });
    final rows = await ApiCatalogRemoteSource(c.api).fetch();
    final a = rows.artifacts.single;
    expect(a['image_url'], 'https://api.museum.test/uploads/x.jpg');
    expect(a['model_url'], isNull);
    expect((a['audio_guides'] as List).single['audio_url'], 'https://api.museum.test/uploads/x.mp3');
  });

  test('server error codes become typed failures', () async {
    final c = client((_) => {'error': 'session_revoked', '_http': 401});
    await expectLater(
      c.api.ok(c.api.get('/api/me/progress', session: 't')),
      throwsA(isA<AppFailure>().having((f) => f.code, 'code', FailureCode.sessionRevoked)),
    );
    final locked = client((_) => {'error': 'account_locked', '_http': 423});
    await expectLater(locked.api.ok(locked.api.post('/api/auth/login')), throwsA(isA<AppFailure>().having((f) => f.code, 'code', FailureCode.accountLocked)));
  });
}
