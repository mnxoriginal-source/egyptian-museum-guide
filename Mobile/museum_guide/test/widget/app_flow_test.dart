import 'package:egyptian_museum_guide/app/localization/app_strings.dart';
import 'package:egyptian_museum_guide/app/router.dart';
import 'package:egyptian_museum_guide/core/errors/app_failure.dart';
import 'package:egyptian_museum_guide/core/storage/secure_store.dart';
import 'package:egyptian_museum_guide/features/access/application/access_controller.dart';
import 'package:egyptian_museum_guide/features/access/data/access_repository.dart';
import 'package:egyptian_museum_guide/features/audio_guide/application/audio_guide_controller.dart';
import 'package:egyptian_museum_guide/features/home/presentation/home_screen.dart';
import 'package:egyptian_museum_guide/shared/data/bundled_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/test_harness.dart';

const ar = AppStrings(AppLocale.ar);
const en = AppStrings(AppLocale.en);

void main() {
  testWidgets('without a session the app opens on the Arabic, right-to-left access screen', (tester) async {
    await pumpApp(tester, await baseOverrides());
    expect(find.text(ar.accessTitle), findsOneWidget);
    expect(find.text(ar.enterMuseum), findsOneWidget);
    final ctx = tester.element(find.text(ar.accessTitle));
    expect(Directionality.of(ctx), TextDirection.rtl);
  });

  testWidgets('a malformed code shows a localized error without calling the server', (tester) async {
    var calls = 0;
    await pumpApp(tester, await baseOverrides(api: fakeApi((method, path, body) {
      if (path != '/api/access/redeem') return null;
      calls++;
      return {'status': 'invalid', '_http': 400};
    })));
    await tester.enterText(find.byType(TextField), 'ABC');
    await tester.tap(find.text(ar.enterMuseum));
    await tester.pumpAndSettle();
    expect(find.text(ar.accessCodeTooShort), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('server-rejected (used) code shows the bilingual reason; English is left-to-right', (tester) async {
    await pumpApp(tester, await baseOverrides(api: fakeApi((method, path, body) => path == '/api/access/redeem' ? {'status': 'used', '_http': 409} : null)));
    await tester.tap(find.text(ar.switchLanguage)); // → English
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(find.text(en.accessTitle))), TextDirection.ltr);
    await tester.enterText(find.byType(TextField), 'abcdefghjk');
    expect(find.text('ABCDE-FGHJK'), findsOneWidget, reason: 'formatter uppercases and inserts the dash');
    await tester.tap(find.text(en.enterMuseum));
    await tester.pumpAndSettle();
    expect(find.text(en.failure(FailureCode.codeUsed)), findsOneWidget);
  });

  testWidgets('a valid code opens the guide home with the bundled catalog', (tester) async {
    final store = InMemorySecureStore();
    await pumpApp(
      tester,
      await baseOverrides(
        secure: store,
        api: fakeApi((method, path, body) => path == '/api/access/redeem'
            ? {'status': 'authorized', 'session_token': 'k' * 43, 'session_id': 's', 'expires_at': DateTime.now().add(const Duration(hours: 3)).toUtc().toIso8601String()}
            : null),
      ),
    );
    await tester.enterText(find.byType(TextField), 'ABCDE-FGHJK');
    await tester.tap(find.text(ar.enterMuseum));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(ar.featured), findsOneWidget);
    expect(find.text(bundledArtifacts.first.nameAr), findsWidgets);
    expect(await store.read(AccessRepository.storageKey), contains('k' * 10));
  });

  testWidgets('a stored session that the server reports revoked is sent back to the access screen', (tester) async {
    await pumpApp(
      tester,
      await baseOverrides(secure: await storeWithSession(), api: fakeApi((method, path, body) => path == '/api/access/session' ? {'status': 'revoked', '_http': 401} : null)),
    );
    expect(find.text(ar.accessTitle), findsOneWidget);
    expect(find.text(ar.failure(FailureCode.sessionRevoked)), findsOneWidget);
  });

  testWidgets('artifact detail shows verification, illustrative image label and unverified location', (tester) async {
    await pumpApp(tester, await baseOverrides(secure: await storeWithSession(), prefs: {'local.preferences.v1': '{"locale":"en"}'}));
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    expect(container.read(accessControllerProvider).isGranted, isTrue);
    container.read(routerProvider).push('/artifact/bastet-cat');
    await tester.pumpAndSettle();
    expect(find.text('Seated Cat Statue · Illustrative'), findsOneWidget);
    expect(find.text(en.illustrativeImage), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(en.illustrative)), findsWidgets);
    expect(find.text('Not verified for this guide.'), findsOneWidget);
    expect(find.text(en.noQrAssigned), findsOneWidget);
  });

  testWidgets('narration falls back to text-to-speech when no recording exists', (tester) async {
    final overrides = await baseOverrides(secure: await storeWithSession(), prefs: {'local.preferences.v1': '{"locale":"en"}'});
    await pumpApp(tester, overrides);
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    final tts = container.read(speechEngineProvider) as FakeSpeechEngine;
    final artifact = bundledArtifacts[1];
    await container.read(audioGuideProvider.notifier).play(artifact, language: AppLocale.en);
    expect(container.read(audioGuideProvider).mode, NarrationMode.tts);
    expect(tts.spoken.single, 'The Rosetta Stone carries a decree in hieroglyphic, Demotic, and Greek scripts.');
    await container.read(audioGuideProvider.notifier).pause();
    expect(container.read(audioGuideProvider).status, PlaybackStatus.paused);
    await container.read(audioGuideProvider.notifier).resume();
    tts.done!(); // sentence finished → next sentence
    expect(tts.spoken.length, 3, reason: 'resume repeats current sentence, then advances');
    await container.read(audioGuideProvider.notifier).stop();
  });

  testWidgets('home screen lays out on a tablet width without overflow', (tester) async {
    await pumpApp(tester, await baseOverrides(secure: await storeWithSession()), size: const Size(1024, 1366));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('maximum in-app text size (160%) with high contrast lays out without overflow', (tester) async {
    await pumpApp(tester, await baseOverrides(secure: await storeWithSession(), prefs: {'local.preferences.v1': '{"locale":"ar","text_scale":1.6,"high_contrast":true}'}));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    container.read(routerProvider).push('/artifact/rosetta-stone');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin routes require a staff role', (tester) async {
    await pumpApp(tester, await baseOverrides(secure: await storeWithSession()));
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    container.read(routerProvider).go('/admin/codes');
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, '/staff/login');
    expect(find.text(ar.staffTitle), findsOneWidget);
    expect(GoRouter.of(tester.element(find.text(ar.staffTitle))), isNotNull);
  });
}
