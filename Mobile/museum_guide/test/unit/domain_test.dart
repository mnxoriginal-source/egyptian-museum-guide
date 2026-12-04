import 'package:egyptian_museum_guide/features/achievements/domain/achievements.dart';
import 'package:egyptian_museum_guide/features/artifacts/domain/catalog.dart';
import 'package:egyptian_museum_guide/features/journey/domain/journey_planner.dart';
import 'package:egyptian_museum_guide/features/museum_map/domain/route_planner.dart';
import 'package:egyptian_museum_guide/features/scanner/domain/qr_payload.dart';
import 'package:egyptian_museum_guide/features/audio_guide/data/audio_engines.dart';
import 'package:egyptian_museum_guide/shared/data/bundled_catalog.dart';
import 'package:egyptian_museum_guide/shared/models/artifact.dart';
import 'package:egyptian_museum_guide/shared/models/museum_map.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> row(String id, {String category = 'pharaohs', Map<String, dynamic> extra = const {}}) => {
      'id': id,
      'name_en': 'DB $id',
      'name_ar': 'قاعدة $id',
      'category_id': category,
      'period_en': 'New Kingdom · x',
      'period_ar': 'الدولة الحديثة · x',
      'summary_en': 's',
      'summary_ar': 's',
      'description_en': 'd',
      'description_ar': 'd',
      'discovery_en': 'Not verified',
      'discovery_ar': 'غير موثق',
      'location_en': 'Not verified',
      'location_ar': 'غير موثق',
      'image_url': null,
      'source_url': null,
      'is_demo': true,
      ...extra,
    };

void main() {
  group('catalog merge (mirrors web guide rules)', () {
    test('bundled-only catalog preserves all five original artifacts and four categories', () {
      final snap = CatalogSnapshot.bundled();
      expect(snap.artifacts.map((a) => a.id), ['tutankhamun-mask', 'rosetta-stone', 'narmer-palette', 'bastet-cat', 'valley-tomb-painting']);
      expect(snap.categories.map((c) => c.id), ['pharaohs', 'gods', 'treasures', 'tombs']);
      expect(snap.byId('bastet-cat')!.verification, VerificationStatus.illustrative);
      expect(snap.artifacts.every((a) => a.imageIsIllustrative), isTrue);
    });

    test('database text wins, bundled image fills the gap and stays labelled illustrative', () {
      final merged = mergeCatalog(RemoteCatalog(artifacts: [row('rosetta-stone')]));
      final a = merged.artifacts.firstWhere((a) => a.id == 'rosetta-stone');
      expect(a.nameEn, 'DB rosetta-stone');
      expect(a.assetImage, 'assets/images/artifacts/rosetta-stone.jpg');
      expect(a.imageIsIllustrative, isTrue);
      expect(a.sourceUrl, 'https://www.britishmuseum.org/collection/object/Y_EA24');
    });

    test('database-only artifacts are kept; unknown categories dropped; bundled-only appended', () {
      final merged = mergeCatalog(RemoteCatalog(artifacts: [row('new-statue'), row('bad', category: 'nope')]));
      final ids = merged.artifacts.map((a) => a.id).toSet();
      expect(ids, containsAll(['new-statue', 'tutankhamun-mask', 'valley-tomb-painting']));
      expect(ids, isNot(contains('bad')));
    });

    test('an uploaded image is not marked illustrative; location, media and audio attach', () {
      final merged = mergeCatalog(RemoteCatalog(
        artifacts: [row('narmer-palette', extra: {'image_url': 'https://cdn.example/n.jpg', 'verification_status': 'verified'})],
        locations: [{'artifact_id': 'narmer-palette', 'hall_id': 'h1', 'verified': true}],
        media: [{'artifact_id': 'narmer-palette', 'media_type': 'model', 'url': 'https://cdn.example/n.glb', 'verified': true}],
        audioGuides: [{'artifact_id': 'narmer-palette', 'language': 'ar', 'audio_url': null, 'transcript': 'نص'}],
      ));
      final a = merged.artifacts.firstWhere((a) => a.id == 'narmer-palette');
      expect(a.imageIsIllustrative, isFalse);
      expect(a.verification, VerificationStatus.verified);
      expect(a.hallId, 'h1');
      expect(a.locationVerified, isTrue);
      expect(a.modelUrl, 'https://cdn.example/n.glb');
      expect(a.audioGuides.single.transcript, 'نص');
    });

    test('rows without verification_status keep the bundled classification', () {
      final merged = mergeCatalog(RemoteCatalog(artifacts: [row('bastet-cat', category: 'gods')]));
      expect(merged.artifacts.firstWhere((a) => a.id == 'bastet-cat').verification, VerificationStatus.illustrative);
    });

    test('snapshot JSON round-trips for the offline cache', () {
      final snap = CatalogSnapshot.bundled();
      final back = CatalogSnapshot.fromJson(snap.toJson());
      expect(back.artifacts.length, snap.artifacts.length);
      expect(back.byId('narmer-palette')!.descriptionAr, snap.byId('narmer-palette')!.descriptionAr);
      expect(back.source, CatalogSource.cache);
    });
  });

  group('search', () {
    final all = CatalogSnapshot.bundled().artifacts;
    test('matches English case-insensitively and by category filter', () {
      expect(searchArtifacts(all, 'ROSETTA').single.id, 'rosetta-stone');
      expect(searchArtifacts(all, '', categoryId: 'tombs').single.id, 'valley-tomb-painting');
    });
    test('Arabic matching folds hamza/alef variants and tashkeel', () {
      expect(searchArtifacts(all, 'حَجَر رشيد').single.id, 'rosetta-stone');
      expect(normalizeForSearch('أإآ'), 'ااا');
      expect(searchArtifacts(all, 'لوحه نارمر').single.id, 'narmer-palette');
    });
  });

  group('QR payloads', () {
    test('accepted forms', () {
      expect(parseQrPayload('emsg://artifact/rosetta-stone'), const ArtifactQr('rosetta-stone'));
      expect(parseQrPayload('EMSG://HALL/hall-10/'), const HallQr('hall-10'));
      expect(parseQrPayload('https://guide.example/artifacts/narmer-palette'), const ArtifactQr('narmer-palette'));
      expect(parseQrPayload(' EMSG:je-1234 '), const LabelQr('JE-1234'));
      expect(artifactQrPayload('x-1'), 'emsg://artifact/x-1');
    });
    test('malformed and hostile content is rejected', () {
      for (final bad in [null, '', 'hello', 'http://guide.example/artifacts/abc', 'javascript:alert(1)', 'emsg://artifact/../etc', 'emsg://artifact/%E0%A4%A', 'https://x.example/artifacts/a/b', 'x' * 600]) {
        expect(parseQrPayload(bad), isNull, reason: '$bad');
      }
    });
  });

  group('indoor routing (verified data only)', () {
    MuseumHall hall(String id, String floor, double x) => MuseumHall(id: id, nameEn: id, nameAr: id, floorId: floor, verified: true, rect: HallRect(x, 0, 10, 10));
    final map = MuseumMapData(
      floors: const [MuseumFloor(id: 'g', nameEn: 'G', nameAr: 'أ', sortOrder: 0), MuseumFloor(id: 'f1', nameEn: '1', nameAr: '1', sortOrder: 1)],
      halls: [hall('a', 'g', 0), hall('b', 'g', 20), hall('c', 'g', 40), hall('d', 'f1', 0)],
      connections: const [
        HallConnection(fromHallId: 'a', toHallId: 'b', distanceM: 20, verified: true, wheelchairAccessible: true),
        HallConnection(fromHallId: 'b', toHallId: 'c', distanceM: 25, verified: true, wheelchairAccessible: true),
        HallConnection(fromHallId: 'a', toHallId: 'c', distanceM: 5, verified: false), // unverified shortcut: must be ignored
        HallConnection(fromHallId: 'c', toHallId: 'd', distanceM: 15, verified: true, connectionType: 'stairs'),
      ],
    );

    test('shortest verified path with measured distance', () {
      final r = findHallRoute(map, 'a', 'c')!;
      expect(r.hallIds, ['a', 'b', 'c']);
      expect(r.distanceM, 45);
    });
    test('step-free routing excludes stairs', () {
      expect(findHallRoute(map, 'a', 'd'), isNotNull);
      expect(findHallRoute(map, 'a', 'd', stepFreeOnly: true), isNull);
    });
    test('no distance is claimed when a segment is unmeasured', () {
      const m = MuseumMapData(
        halls: [MuseumHall(id: 'a', nameEn: 'a', nameAr: 'a'), MuseumHall(id: 'b', nameEn: 'b', nameAr: 'b')],
        connections: [HallConnection(fromHallId: 'a', toHallId: 'b', verified: true)],
      );
      final r = findHallRoute(m, 'a', 'b')!;
      expect(r.hallIds, ['a', 'b']);
      expect(r.distanceM, isNull);
    });
    test('unknown halls give no route', () => expect(findHallRoute(map, 'a', 'zzz'), isNull));
  });

  group('journey planner', () {
    final catalog = CatalogSnapshot.bundled().artifacts;
    test('preset durations map to stop counts and respect interests', () {
      expect(stopsForMinutes(30), 3);
      expect(stopsForMinutes(60), 6);
      final j = planJourney(id: 'j', catalog: catalog, minutes: 30, interests: {'pharaohs'});
      expect(j.artifactIds, ['rosetta-stone', 'narmer-palette']);
      expect(j.routed, isFalse, reason: 'bundled locations are unverified');
    });
    test('prefers unvisited artifacts', () {
      final j = planJourney(id: 'j', catalog: catalog, minutes: 30, interests: const {}, visited: {'tutankhamun-mask'});
      expect(j.artifactIds.first, isNot('tutankhamun-mask'));
    });
    test('orders by floor/hall only when every location is verified', () {
      final map = MuseumMapData(
        floors: const [MuseumFloor(id: 'g', nameEn: 'G', nameAr: 'G', sortOrder: 0), MuseumFloor(id: 'u', nameEn: 'U', nameAr: 'U', sortOrder: 1)],
        halls: const [MuseumHall(id: 'up', nameEn: 'up', nameAr: 'up', floorId: 'u'), MuseumHall(id: 'down', nameEn: 'down', nameAr: 'down', floorId: 'g')],
      );
      final a = bundledArtifacts[0].copyWith(hallId: 'up', locationVerified: true);
      final b = bundledArtifacts[1].copyWith(hallId: 'down', locationVerified: true);
      final ordered = orderByLocation([a, b], map);
      expect(ordered.routed, isTrue);
      expect(ordered.artifacts.map((x) => x.id), [b.id, a.id]);
      final unverified = orderByLocation([a, bundledArtifacts[2]], map);
      expect(unverified.routed, isFalse);
    });
    test('journey progress tracks completed stops', () {
      final j = customJourney(id: 'c', picks: catalog.take(2).toList());
      expect(j.nextArtifactId, catalog.first.id);
      final done = j.copyWith(completedIds: [catalog.first.id]);
      expect(done.progress, 0.5);
      expect(done.nextArtifactId, catalog[1].id);
    });
  });

  group('achievements', () {
    final catalog = CatalogSnapshot.bundled().artifacts;
    test('unlock rules', () {
      expect(evaluateAchievements(visitedIds: {}, catalog: catalog, journeysCompleted: 0), isEmpty);
      expect(evaluateAchievements(visitedIds: {'rosetta-stone'}, catalog: catalog, journeysCompleted: 0), {'first-discovery', 'pharaoh-explorer'});
      final all = evaluateAchievements(visitedIds: catalog.map((a) => a.id).toSet(), catalog: catalog, journeysCompleted: 1);
      expect(all, containsAll(['museum-explorer', 'journey-complete', 'tomb-seeker', 'gods-explorer', 'treasure-hunter']));
    });
    test('visits to artifacts no longer in the catalog do not count', () {
      expect(evaluateAchievements(visitedIds: {'deleted-item'}, catalog: catalog, journeysCompleted: 0), isEmpty);
    });
  });

  test('narration splits into sentences in both languages', () {
    expect(splitSentences('One. Two? Three!'), ['One.', 'Two?', 'Three!']);
    expect(splitSentences('جملة أولى. جملة ثانية؟ ثالثة'), ['جملة أولى.', 'جملة ثانية؟', 'ثالثة']);
    expect(splitSentences('no punctuation'), ['no punctuation']);
  });
}
