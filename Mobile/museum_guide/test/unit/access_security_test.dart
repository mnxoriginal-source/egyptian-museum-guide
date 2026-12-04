import 'dart:convert';

import 'package:egyptian_museum_guide/app/router.dart';
import 'package:egyptian_museum_guide/core/config/app_config.dart';
import 'package:egyptian_museum_guide/core/errors/app_failure.dart';
import 'package:egyptian_museum_guide/core/network/api_client.dart';
import 'package:egyptian_museum_guide/core/storage/secure_store.dart';
import 'package:egyptian_museum_guide/features/access/application/access_controller.dart';
import 'package:egyptian_museum_guide/features/access/data/access_repository.dart';
import 'package:egyptian_museum_guide/shared/models/visit_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const config = AppConfig(apiBaseUrl: 'https://api.museum.test');

({AccessRepository repo, InMemorySecureStore store, List<http.Request> requests}) build(
  http.Response Function(http.Request) respond, {
  AppConfig cfg = config,
  DateTime Function()? clock,
}) {
  final requests = <http.Request>[];
  final client = MockClient((req) async {
    requests.add(req);
    return respond(req);
  });
  final store = InMemorySecureStore();
  return (
    repo: AccessRepository(client: ApiClient(config: cfg, httpClient: client), store: store, config: cfg, clock: clock),
    store: store,
    requests: requests,
  );
}

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  group('AccessCodeFormat', () {
    test('accepts staff display format, lowercase and spaces', () {
      expect(AccessCodeFormat.normalize('abcde-fghjk'), 'ABCDEFGHJK');
      expect(AccessCodeFormat.normalize(' ABCDE FGHJK '), 'ABCDEFGHJK');
    });
    test('rejects ambiguous characters, wrong length and injection attempts', () {
      for (final bad in ['ABCDE-FGHI0', 'ABCDE', 'ABCDEFGHJKMN', "'; DROP TABLE x;--", '']) {
        expect(AccessCodeFormat.normalize(bad), isNull, reason: bad);
      }
    });
  });

  group('AccessRepository.redeem', () {
    test('stores the server-issued token only on "authorized"', () async {
      final expires = DateTime.utc(2030, 1, 1, 18);
      final t = build((_) => json({'status': 'authorized', 'session_token': 'x' * 43, 'session_id': 'sid', 'expires_at': expires.toIso8601String()}));
      final session = await t.repo.redeem('abcde-fghjk');
      expect(session.token, 'x' * 43);
      expect(session.expiresAt, expires);
      expect(await t.store.read(AccessRepository.storageKey), contains('sid'));
      // The normalized code is sent, never a locally-derived "approved" flag.
      final body = jsonDecode(t.requests.single.body) as Map;
      expect(body, {'code': 'ABCDEFGHJK'});
      expect(t.requests.single.url.path, '/api/access/redeem');
      expect(t.requests.single.headers.containsKey('Authorization'), isFalse, reason: 'visitors send no staff token');
    });

    final cases = {
      'invalid': (400, FailureCode.invalidCode),
      'used': (409, FailureCode.codeUsed),
      'expired': (409, FailureCode.codeExpired),
      'revoked': (409, FailureCode.codeRevoked),
      'rate_limited': (429, FailureCode.rateLimited),
    };
    cases.forEach((status, expected) {
      test('maps "$status" to ${expected.$2} and stores nothing', () async {
        final t = build((_) => json({'status': status}, expected.$1));
        await expectLater(t.repo.redeem('ABCDE-FGHJK'), throwsA(isA<AppFailure>().having((f) => f.code, 'code', expected.$2)));
        expect(await t.store.read(AccessRepository.storageKey), isNull);
      });
    });

    test('malformed codes never reach the network', () async {
      final t = build((_) => json({'status': 'authorized'}));
      await expectLater(t.repo.redeem('nope'), throwsA(isA<AppFailure>()));
      expect(t.requests, isEmpty);
    });

    test('rejects a malformed "authorized" response (short token)', () async {
      final t = build((_) => json({'status': 'authorized', 'session_token': 'short', 'expires_at': '2030-01-01T00:00:00Z'}));
      await expectLater(t.repo.redeem('ABCDE-FGHJK'), throwsA(isA<AppFailure>()));
      expect(await t.store.read(AccessRepository.storageKey), isNull);
    });

    test('backend not configured fails closed', () async {
      final t = build((_) => json({}), cfg: const AppConfig(apiBaseUrl: ''));
      await expectLater(t.repo.redeem('ABCDE-FGHJK'), throwsA(isA<AppFailure>().having((f) => f.code, 'code', FailureCode.backendNotConfigured)));
    });

    test('server 5xx surfaces as a failure, not access', () async {
      final t = build((_) => json({'error': 'internal_error'}, 500));
      await expectLater(t.repo.redeem('ABCDE-FGHJK'), throwsA(isA<AppFailure>()));
    });
  });

  group('AccessRepository.validate', () {
    final session = AccessSession(token: 't' * 43, expiresAt: DateTime.utc(2030));
    test('sends the token in x-museum-session and maps statuses', () async {
      for (final (status, expected) in [('active', SessionCheck.active), ('expired', SessionCheck.expired), ('revoked', SessionCheck.revoked), ('invalid', SessionCheck.invalid)]) {
        final t = build((_) => json({'status': status}, status == 'active' ? 200 : 401));
        expect(await t.repo.validate(session), expected);
        expect(t.requests.single.headers['x-museum-session'], 't' * 43);
      }
    });

    test('locally expired sessions are rejected without asking the server', () async {
      final t = build((_) => json({'status': 'active'}), clock: () => DateTime.utc(2031));
      expect(await t.repo.validate(session), SessionCheck.expired);
      expect(t.requests, isEmpty);
    });

    test('network failure is reported as offline (grace until server expiry)', () async {
      final t = build((_) => throw http.ClientException('down'));
      expect(await t.repo.validate(session), SessionCheck.offline);
    });

    test('end() clears the token even if the server is unreachable', () async {
      final t = build((_) => throw http.ClientException('down'));
      await t.store.write(AccessRepository.storageKey, jsonEncode(session.toJson()));
      await t.repo.end(session);
      expect(await t.store.read(AccessRepository.storageKey), isNull);
    });

    test('dev preview is refused unless explicitly enabled', () async {
      final t = build((_) => json({}));
      await expectLater(t.repo.startDevPreview(), throwsA(isA<AppFailure>()));
      // A stored dev-preview token from another build is discarded.
      await t.store.write(AccessRepository.storageKey, jsonEncode(AccessSession(token: 'dev', expiresAt: DateTime.utc(2099), isDevPreview: true).toJson()));
      expect(await t.repo.readStored(), isNull);
    });

    test('corrupted stored session is discarded', () async {
      final t = build((_) => json({}));
      await t.store.write(AccessRepository.storageKey, '{not json');
      expect(await t.repo.readStored(), isNull);
      expect(await t.store.read(AccessRepository.storageKey), isNull);
    });
  });

  group('route guard', () {
    String? go(String path, AccessStatus access, {bool staff = false}) =>
        guardRedirect(access: access, isStaff: staff, staffLoading: false, uri: Uri.parse(path));

    test('denied visitors can only reach /access and staff sign-in', () {
      for (final p in ['/', '/artifact/rosetta-stone', '/map', '/companion', '/donate', '/scan']) {
        expect(go(p, AccessStatus.denied), '/access', reason: p);
      }
      expect(go('/access', AccessStatus.denied), isNull);
      expect(go('/staff/login', AccessStatus.denied), isNull);
    });

    test('granted visitors pass, and are sent home from /access', () {
      expect(go('/artifact/x', AccessStatus.granted), isNull);
      expect(go('/access', AccessStatus.granted), '/');
    });

    test('checking parks on splash and returns to the original deep link', () {
      final r = go('/artifact/narmer-palette', AccessStatus.checking)!;
      expect(r, startsWith('/splash?from='));
      expect(go(r, AccessStatus.granted), '/artifact/narmer-palette');
    });

    test('admin needs a staff role regardless of visitor access', () {
      expect(go('/admin', AccessStatus.granted), startsWith('/staff/login'));
      expect(go('/admin/codes', AccessStatus.denied, staff: true), isNull);
    });

    test('return paths cannot redirect off-app', () {
      expect(safeReturnPath('//evil.example'), isNull);
      expect(safeReturnPath('https://evil.example'), isNull);
      expect(safeReturnPath('/access'), isNull);
      expect(safeReturnPath('/map'), '/map');
    });
  });

  test('plain HTTP is accepted only for a local development server', () {
    AppConfig c(String url) => AppConfig(apiBaseUrl: url);
    expect(c('https://api.your-museum.org').isBackendConfigured, isTrue);
    expect(c('http://10.0.2.2:5080').isBackendConfigured, isTrue);
    expect(c('http://127.0.0.1:5080').isBackendConfigured, isTrue);
    expect(c('http://10.0.2.2:5080').isLocalBackend, isTrue);
    expect(c('http://museum.example.com').isBackendConfigured, isFalse);
    expect(c('ftp://127.0.0.1').isBackendConfigured, isFalse);
    expect(c('').isBackendConfigured, isFalse);
    expect(c('http://10.0.2.2:5080').apiUri('/api/catalog').toString(), 'http://10.0.2.2:5080/api/catalog');
    expect(c('http://10.0.2.2:5080/').resolveMediaUrl('/uploads/a.png'), 'http://10.0.2.2:5080/uploads/a.png');
    expect(c('http://10.0.2.2:5080').resolveMediaUrl('https://cdn.example/x.png'), 'https://cdn.example/x.png');
  });

  test('AppFailure flags visit-ending failures', () {
    expect(const AppFailure(FailureCode.sessionRevoked).endsVisit, isTrue);
    expect(const AppFailure(FailureCode.network).endsVisit, isFalse);
    expect(AppFailure.fromServer('session_expired').code, FailureCode.sessionExpired);
    expect(AppFailure.fromServer('weird', httpStatus: 403).code, FailureCode.forbidden);
  });
}
