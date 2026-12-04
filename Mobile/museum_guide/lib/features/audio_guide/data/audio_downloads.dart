import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/app_failure.dart';

/// Stores recorded narration on the device for offline listening.
abstract class AudioDownloads {
  bool get supported;
  Future<String?> localPath(String url);
  Future<String> download(String url);
  Future<void> remove(String url);
}

class FileAudioDownloads implements AudioDownloads {
  FileAudioDownloads({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  static const _maxBytes = 60 * 1024 * 1024;

  @override
  bool get supported => !kIsWeb;

  Future<File> _fileFor(String url) async {
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/audio_guides');
    if (!dir.existsSync()) await dir.create(recursive: true);
    final name = sha1.convert(url.codeUnits).toString();
    final ext = RegExp(r'\.(mp3|m4a|aac|ogg|wav)$', caseSensitive: false).firstMatch(Uri.parse(url).path)?.group(0) ?? '.mp3';
    return File('${dir.path}/$name$ext');
  }

  @override
  Future<String?> localPath(String url) async {
    if (!supported) return null;
    final f = await _fileFor(url);
    return f.existsSync() && f.lengthSync() > 0 ? f.path : null;
  }

  @override
  Future<String> download(String url) async {
    if (!supported) throw const AppFailure(FailureCode.storage, 'downloads_unsupported_on_web');
    final uri = Uri.parse(url);
    if (uri.scheme != 'https') throw const AppFailure(FailureCode.invalidInput, 'https_only');
    final file = await _fileFor(url);
    final tmp = File('${file.path}.part');
    try {
      final res = await _http.send(http.Request('GET', uri));
      if (res.statusCode != 200) throw AppFailure(FailureCode.network, 'http_${res.statusCode}');
      final sink = tmp.openWrite();
      var bytes = 0;
      await for (final chunk in res.stream) {
        bytes += chunk.length;
        if (bytes > _maxBytes) {
          await sink.close();
          throw const AppFailure(FailureCode.storage, 'too_large');
        }
        sink.add(chunk);
      }
      await sink.close();
      await tmp.rename(file.path);
      return file.path;
    } on AppFailure {
      if (tmp.existsSync()) await tmp.delete();
      rethrow;
    } on Object catch (e) {
      if (tmp.existsSync()) await tmp.delete();
      throw AppFailure(FailureCode.network, '$e');
    }
  }

  @override
  Future<void> remove(String url) async {
    if (!supported) return;
    final f = await _fileFor(url);
    if (f.existsSync()) await f.delete();
  }
}
