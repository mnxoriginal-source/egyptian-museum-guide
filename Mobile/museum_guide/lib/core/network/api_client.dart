import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../errors/app_failure.dart';

class ApiResponse {
  const ApiResponse(this.status, this.data);
  final int status;

  /// Decoded JSON body: a Map, a List, or null for empty responses.
  final Object? data;

  bool get ok => status >= 200 && status < 300;

  Map<String, dynamic> get map => data is Map<String, dynamic> ? data as Map<String, dynamic> : const {};
  List<dynamic> get list => data is List ? data as List : const [];
}

/// Thin, testable client for the museum API (Backend/MuseumGuide_API).
///
/// Sends the staff JWT when a staff member is signed in, and the opaque visit token in
/// `X-Museum-Session` for visitor calls. Never sends secrets.
class ApiClient {
  ApiClient({
    required this.config,
    http.Client? httpClient,
    this.staffToken,
    this.timeout = const Duration(seconds: 20),
  }) : _http = httpClient ?? http.Client();

  static const sessionHeader = 'X-Museum-Session';

  final AppConfig config;
  final http.Client _http;
  final String? Function()? staffToken;
  final Duration timeout;

  Future<ApiResponse> get(String path, {String? session, bool staff = false}) =>
      _send('GET', path, session: session, staff: staff);

  Future<ApiResponse> post(String path, {Object? body, String? session, bool staff = false}) =>
      _send('POST', path, body: body, session: session, staff: staff);

  Future<ApiResponse> put(String path, {Object? body, String? session, bool staff = false}) =>
      _send('PUT', path, body: body, session: session, staff: staff);

  Future<ApiResponse> delete(String path, {String? session, bool staff = false}) =>
      _send('DELETE', path, session: session, staff: staff);

  /// Like the verbs above, but throws [AppFailure] for any non-2xx response.
  Future<ApiResponse> ok(Future<ApiResponse> call) async {
    final res = await call;
    if (!res.ok) {
      throw AppFailure.fromServer((res.map['error'] ?? res.map['status']) as String?, httpStatus: res.status);
    }
    return res;
  }

  /// Multipart upload (admin media).
  Future<ApiResponse> upload(String path, {required List<int> bytes, required String filename}) async {
    _requireConfigured();
    final request = http.MultipartRequest('POST', config.apiUri(path))
      ..headers.addAll(_headers(null, staff: true, json: false))
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    return _guard(() async => http.Response.fromStream(await _http.send(request).timeout(const Duration(minutes: 3))));
  }

  void _requireConfigured() {
    if (!config.isBackendConfigured) throw const AppFailure(FailureCode.backendNotConfigured);
  }

  Map<String, String> _headers(String? session, {required bool staff, bool json = true}) {
    final token = staff ? staffToken?.call() : null;
    return {
      if (json) 'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      sessionHeader: ?session,
    };
  }

  Future<ApiResponse> _send(String method, String path, {Object? body, String? session, required bool staff}) {
    _requireConfigured();
    final request = http.Request(method, config.apiUri(path))..headers.addAll(_headers(session, staff: staff));
    if (body != null) request.body = jsonEncode(body);
    return _guard(() async => http.Response.fromStream(await _http.send(request).timeout(timeout)));
  }

  Future<ApiResponse> _guard(Future<http.Response> Function() run) async {
    http.Response response;
    try {
      response = await run();
    } on TimeoutException {
      throw const AppFailure(FailureCode.timeout);
    } on http.ClientException catch (e) {
      throw AppFailure(FailureCode.network, e.message);
    }
    Object? data;
    if (response.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        if (response.statusCode >= 500) throw AppFailure(FailureCode.unknown, 'http_${response.statusCode}');
        data = null;
      }
    }
    final res = ApiResponse(response.statusCode, data);
    if (response.statusCode >= 500) {
      throw AppFailure.fromServer(res.map['error'] as String?, httpStatus: response.statusCode);
    }
    return res;
  }
}
