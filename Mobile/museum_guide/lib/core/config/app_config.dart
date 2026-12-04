import 'package:flutter/foundation.dart';

/// Build-time configuration, injected with `--dart-define-from-file=env/<env>.json`
/// or `--dart-define=API_BASE_URL=...`.
///
/// Only the public API address lives here. Database passwords, signing keys, the AI
/// key and payment secrets stay in the backend's configuration, never in the app.
@immutable
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    this.environment = 'development',
    this.allowDevPreviewAccess = false,
    this.publicGuideBaseUrl = '',
  });

  factory AppConfig.fromEnvironment() => const AppConfig(
        apiBaseUrl: String.fromEnvironment('API_BASE_URL'),
        environment: String.fromEnvironment('APP_ENV', defaultValue: 'development'),
        allowDevPreviewAccess: bool.fromEnvironment('DEV_PREVIEW_ACCESS'),
        publicGuideBaseUrl: String.fromEnvironment('PUBLIC_GUIDE_BASE_URL'),
      );

  /// e.g. http://10.0.2.2:5080 (Android emulator → this PC) or https://api.your-museum.org
  final String apiBaseUrl;
  final String environment;

  /// Lets developers open the guide without a museum code. Honoured only in debug
  /// builds and always shown with a "development preview" banner.
  final bool allowDevPreviewAccess;

  /// Base URL used when printing QR labels that link to a web page for an artifact.
  final String publicGuideBaseUrl;

  /// Hosts that mean "the API running on this developer machine".
  /// 10.0.2.2 is the host computer as seen from the Android emulator.
  static const localHosts = {'localhost', '127.0.0.1', '10.0.2.2', '::1'};

  /// True for this machine and for private home/office network addresses
  /// (10.x, 172.16–31.x, 192.168.x), i.e. a museum or developer LAN.
  static bool isLocalOrPrivateHost(String host) {
    if (localHosts.contains(host)) return true;
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final n = parts.map(int.tryParse).toList();
    if (n.any((x) => x == null || x < 0 || x > 255)) return false;
    final a = n[0]!, b = n[1]!;
    return a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168);
  }

  /// HTTPS is required on the internet. Plain HTTP is accepted only for this machine
  /// and private network addresses (the API running on a PC in the same Wi-Fi).
  static bool isAcceptableApiUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty || uri.hasQuery || uri.hasFragment) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' && isLocalOrPrivateHost(uri.host);
  }

  bool get isBackendConfigured => isAcceptableApiUrl(apiBaseUrl);

  bool get isLocalBackend => isLocalOrPrivateHost(Uri.tryParse(apiBaseUrl)?.host ?? '');

  AppConfig copyWith({String? apiBaseUrl}) => AppConfig(
        apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
        environment: environment,
        allowDevPreviewAccess: allowDevPreviewAccess,
        publicGuideBaseUrl: publicGuideBaseUrl,
      );

  bool get devPreviewEnabled => kDebugMode && allowDevPreviewAccess;

  String get _base => apiBaseUrl.endsWith('/') ? apiBaseUrl.substring(0, apiBaseUrl.length - 1) : apiBaseUrl;

  Uri apiUri(String path) => Uri.parse('$_base$path');

  /// Uploaded media comes back as "/uploads/..."; make it absolute for image/audio players.
  String? resolveMediaUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('/')) return '$_base$url';
    return url;
  }
}
