import 'package:flutter/foundation.dart';

sealed class QrTarget {
  const QrTarget();
}

@immutable
class ArtifactQr extends QrTarget {
  const ArtifactQr(this.id);
  final String id;
  @override
  bool operator ==(Object other) => other is ArtifactQr && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class HallQr extends QrTarget {
  const HallQr(this.id);
  final String id;
  @override
  bool operator ==(Object other) => other is HallQr && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class LabelQr extends QrTarget {
  const LabelQr(this.code);
  final String code;
  @override
  bool operator ==(Object other) => other is LabelQr && other.code == code;
  @override
  int get hashCode => code.hashCode;
}

final _idPattern = RegExp(r'^[a-z0-9][a-z0-9-]{1,79}$');
final _schemePattern = RegExp(r'^emsg://(artifact|hall)/([^/?#\s]+)/?$', caseSensitive: false);
final _labelPattern = RegExp(r'^EMSG:([A-Z0-9-]{3,40})$', caseSensitive: false);
final _webPathPattern = RegExp(r'^/artifacts/([^/]+)/?$');

/// Parses scanner output. Mirrors `parseQrPayload` in the Edge Functions;
/// anything not in an accepted form is rejected (never opened as a URL).
QrTarget? parseQrPayload(String? raw) {
  if (raw == null) return null;
  final value = raw.trim();
  if (value.isEmpty || value.length > 512) return null;

  final scheme = _schemePattern.firstMatch(value);
  if (scheme != null) {
    final id = _decode(scheme.group(2)!).toLowerCase();
    if (!_idPattern.hasMatch(id)) return null;
    return scheme.group(1)!.toLowerCase() == 'hall' ? HallQr(id) : ArtifactQr(id);
  }
  final label = _labelPattern.firstMatch(value);
  if (label != null) return LabelQr(label.group(1)!.toUpperCase());

  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  final match = _webPathPattern.firstMatch(uri.path);
  if (match == null) return null;
  final id = _decode(match.group(1)!).toLowerCase();
  return _idPattern.hasMatch(id) ? ArtifactQr(id) : null;
}

String _decode(String value) {
  try {
    return Uri.decodeComponent(value);
  } on ArgumentError {
    return '';
  } on FormatException {
    return '';
  }
}

/// Text to encode on a printed label for an artifact.
String artifactQrPayload(String artifactId) => 'emsg://artifact/$artifactId';
String hallQrPayload(String hallId) => 'emsg://hall/$hallId';
