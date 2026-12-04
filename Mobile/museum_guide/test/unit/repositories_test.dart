import 'dart:convert';

import 'package:egyptian_museum_guide/core/errors/app_failure.dart';
import 'package:egyptian_museum_guide/core/network/api_client.dart';
import 'package:egyptian_museum_guide/core/storage/local_cache.dart';
import 'package:egyptian_museum_guide/features/artifacts/data/catalog_repository.dart';
import 'package:egyptian_museum_guide/features/artifacts/domain/catalog.dart';
import 'package:egyptian_museum_guide/features/donations/data/donation_repository.dart';
import 'package:egyptian_museum_guide/features/favorites/data/favorites_repository.dart';
import 'package:egyptian_museum_guide/shared/models/visit_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_harness.dart' show testConfig;

class FakeFavoritesRemote implements FavoritesRemote {
  final server = <String>{};
  final failing = <String>{};
  int calls = 0;

  @override
  Future<Set<String>> fetch(String userId) async => {...server};
  @override
  Future<void> add(String userId, String artifactId) async {
    calls++;
    if (failing.contains(artifactId)) throw Exception('offline');
    server.add(artifactId);
  }

  @override
  Future<void> remove(String userId, String artifactId) async {
    calls++;
    if (failing.contains(artifactId)) throw Exception('offline');
    server.remove(artifactId);
  }
}

class FakeCatalogRemote implements CatalogRemoteSource {
  FakeCatalogRemote({this.fail = false});
  bool fail;
  @override
  Future<RemoteCatalog> fetch() async {
    if (fail) throw Exception('offline');
    return const RemoteCatalog(artifacts: [
      {'id': 'new-stela', 'name_en': 'Stela', 'name_ar': 'لوحة', 'category_id': 'tombs', 'verification_status': 'verified', 'is_demo': false},
    ]);
  }
}

Future<LocalCache> cache() async {
  SharedPreferences.setMockInitialValues({});
  return LocalCache(await SharedPreferences.getInstance());
}

void main() {
  group('FavoritesRepository (offline-first sync)', () {
    test('toggle works offline and is queued', () async {
      final repo = FavoritesRepository(cache: await cache());
      expect(await repo.toggle('a'), {'a'});
      expect(repo.queue().single.add, isTrue);
      expect(await repo.toggle('a'), isEmpty);
      expect(repo.queue().single.add, isFalse, reason: 'latest op per artifact wins');
      expect(await repo.sync('user'), isEmpty, reason: 'no remote → local only');
    });

    test('sync pushes queued ops and merges favorites from other devices', () async {
      final remote = FakeFavoritesRemote()..server.add('from-tablet');
      final repo = FavoritesRepository(cache: await cache(), remote: remote);
      await repo.toggle('local-1');
      final ids = await repo.sync('user');
      expect(ids, {'from-tablet', 'local-1'});
      expect(repo.queue(), isEmpty);
      expect(repo.local(), ids);
    });

    test('a queued local removal wins over the server copy', () async {
      final remote = FakeFavoritesRemote()..server.addAll({'x', 'y'});
      final repo = FavoritesRepository(cache: await cache(), remote: remote);
      await repo.sync('user');
      await repo.toggle('x'); // remove locally
      remote.failing.add('x'); // push fails this time
      final ids = await repo.sync('user');
      expect(ids, {'y'}, reason: 'pending removal is applied on top of server state');
      expect(repo.queue().single.artifactId, 'x');
      remote.failing.clear();
      expect(await repo.sync('user'), {'y'});
      expect(remote.server, {'y'});
      expect(repo.queue(), isEmpty);
    });

    test('no user id → nothing sent', () async {
      final remote = FakeFavoritesRemote();
      final repo = FavoritesRepository(cache: await cache(), remote: remote);
      await repo.toggle('a');
      await repo.sync(null);
      expect(remote.calls, 0);
    });
  });

  group('CatalogRepository (offline catalog)', () {
    test('first launch with no cache uses the bundled catalog', () async {
      final repo = CatalogRepository(cache: await cache(), remote: FakeCatalogRemote());
      expect(repo.local().source, CatalogSource.bundled);
    });

    test('refresh merges, caches, and the cache is used next time', () async {
      final c = await cache();
      final repo = CatalogRepository(cache: c, remote: FakeCatalogRemote());
      final snap = await repo.refresh();
      expect(snap.source, CatalogSource.remote);
      expect(snap.byId('new-stela'), isNotNull);
      final offline = CatalogRepository(cache: c, remote: FakeCatalogRemote(fail: true));
      expect(offline.local().source, CatalogSource.cache);
      expect(offline.local().byId('new-stela'), isNotNull);
      await expectLater(offline.refresh(), throwsException);
    });
  });

  group('DonationRepository', () {
    http.Response j(Object body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    final donation = {'id': 'd1', 'amount_egp': 100, 'purpose': 'education', 'payment_status': 'pending', 'is_sandbox': true, 'created_at': '2026-12-03T10:00:00Z'};

    test('sandbox initiation never yields a confirmed donation', () async {
      final repo = DonationRepository(ApiClient(config: testConfig, httpClient: MockClient((_) async => j({'mode': 'sandbox', 'donation': donation, 'checkout_url': null}))));
      final start = await repo.initiate(session: 's', amountEgp: 100, purpose: 'education');
      expect(start.sandbox, isTrue);
      expect(start.donation.status, DonationStatus.pending);
      expect(start.checkoutUrl, isNull);
    });

    test('client-side validation blocks bad amounts before the network', () async {
      var hit = false;
      final repo = DonationRepository(ApiClient(config: testConfig, httpClient: MockClient((_) async {
        hit = true;
        return j({});
      })));
      for (final bad in [0, -5, maxDonationEgp + 1]) {
        await expectLater(repo.initiate(session: 's', amountEgp: bad, purpose: 'education'), throwsA(isA<AppFailure>()));
      }
      await expectLater(repo.initiate(session: 's', amountEgp: 10, purpose: 'other'), throwsA(isA<AppFailure>()));
      expect(hit, isFalse);
    });

    test('non-https checkout URLs are refused', () async {
      final repo = DonationRepository(ApiClient(config: testConfig, httpClient: MockClient((_) async => j({'mode': 'live', 'donation': donation, 'checkout_url': 'http://pay.example'}))));
      await expectLater(repo.initiate(session: 's', amountEgp: 100, purpose: 'education'), throwsA(isA<AppFailure>()));
    });

    test('server sign-in requirement surfaces as a failure', () async {
      final repo = DonationRepository(ApiClient(config: testConfig, httpClient: MockClient((_) async => j({'error': 'sign_in_required'}, 401))));
      await expectLater(repo.history(session: 's'), throwsA(isA<AppFailure>().having((f) => f.code, 'code', FailureCode.signInRequired)));
    });
  });

  test('ApiClient maps timeouts and network errors', () async {
    final slow = ApiClient(config: testConfig, timeout: const Duration(milliseconds: 10), httpClient: MockClient((_) => Future.delayed(const Duration(seconds: 1), () => http.Response('{}', 200))));
    await expectLater(slow.get('/x'), throwsA(isA<AppFailure>().having((f) => f.code, 'code', FailureCode.timeout)));
    final down = ApiClient(config: testConfig, httpClient: MockClient((_) async => throw http.ClientException('no route')));
    await expectLater(down.get('/x'), throwsA(isA<AppFailure>().having((f) => f.code, 'code', FailureCode.network)));
  });
}
