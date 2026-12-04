import 'package:egyptian_museum_guide/app/providers.dart';
import 'package:egyptian_museum_guide/core/config/app_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('API address rules', () {
    test('HTTPS is always accepted; HTTP only for this device and private networks', () {
      for (final ok in [
        'https://api.museum.org',
        'http://localhost:5080',
        'http://10.0.2.2:5080',
        'http://192.168.100.122:5080',
        'http://10.1.2.3:5080',
        'http://172.16.0.5:5080',
        'http://172.31.255.1:5080',
      ]) {
        expect(AppConfig.isAcceptableApiUrl(ok), isTrue, reason: ok);
      }
      for (final bad in [
        'http://api.museum.org',
        'http://8.8.8.8:5080',
        'http://172.32.0.1:5080',
        'http://192.169.1.1',
        'http://192.168.1.999',
        'ftp://192.168.1.2',
        'http://192.168.1.2/?q=1',
        '',
      ]) {
        expect(AppConfig.isAcceptableApiUrl(bad), isFalse, reason: bad);
      }
    });

    test('typed addresses are normalised', () {
      expect(ServerUrlController.normalize(' 192.168.1.20:5080/ '), 'http://192.168.1.20:5080');
      expect(ServerUrlController.normalize('https://api.museum.org/'), 'https://api.museum.org');
      expect(ServerUrlController.normalize('museum.example.com'), isNull, reason: 'public host over HTTP');
      expect(ServerUrlController.normalize('   '), isNull);
    });
  });

  test('the address saved on the device overrides the build default and survives restarts', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer make() => ProviderContainer(overrides: [
          buildConfigProvider.overrideWithValue(const AppConfig(apiBaseUrl: 'http://10.0.2.2:5080')),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ]);

    final c = make();
    expect(c.read(appConfigProvider).apiBaseUrl, 'http://10.0.2.2:5080');
    expect(await c.read(serverUrlProvider.notifier).set('192.168.100.122:5080'), isTrue);
    expect(c.read(appConfigProvider).apiBaseUrl, 'http://192.168.100.122:5080');
    expect(c.read(apiClientProvider).config.apiUri('/health').toString(), 'http://192.168.100.122:5080/health');
    expect(await c.read(serverUrlProvider.notifier).set('http://evil.example.com'), isFalse);
    c.dispose();

    final restarted = make();
    expect(restarted.read(appConfigProvider).apiBaseUrl, 'http://192.168.100.122:5080');
    await restarted.read(serverUrlProvider.notifier).reset();
    expect(restarted.read(appConfigProvider).apiBaseUrl, 'http://10.0.2.2:5080');
    restarted.dispose();
  });
}
