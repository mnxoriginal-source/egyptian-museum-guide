import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';

import '../../../app/localization/app_strings.dart';

/// Recorded narration player.
abstract class AudioEngine {
  Stream<Duration> get position;
  Stream<bool> get completed;
  Future<Duration?> load(String source, {required bool isFile});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

class JustAudioEngine implements AudioEngine {
  JustAudioEngine() {
    // Spoken-word session: ducks other audio, keeps playing with the screen
    // locked (iOS needs UIBackgroundModes=audio, set in Info.plist).
    AudioSession.instance.then((s) => s.configure(const AudioSessionConfiguration.speech())).ignore();
  }

  final _player = AudioPlayer();

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<bool> get completed => _player.processingStateStream.map((s) => s == ProcessingState.completed);

  @override
  Future<Duration?> load(String source, {required bool isFile}) =>
      isFile ? _player.setFilePath(source) : _player.setUrl(source);

  @override
  Future<void> play() async => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    await _player.seek(Duration.zero);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() => _player.dispose();
}

/// Text-to-speech fallback when no recorded narration exists.
abstract class SpeechEngine {
  Future<bool> isLanguageAvailable(AppLocale locale);
  Future<void> speak(String text, {required AppLocale locale, required double rate});
  Future<void> stop();
  set onDone(VoidCallback? callback);
  set onError(VoidCallback? callback);
}

class FlutterTtsEngine implements SpeechEngine {
  FlutterTtsEngine() {
    _tts.setCompletionHandler(() => _onDone?.call());
    _tts.setErrorHandler((_) => _onError?.call());
    if (!kIsWeb) _tts.awaitSpeakCompletion(false);
  }

  final _tts = FlutterTts();
  VoidCallback? _onDone;
  VoidCallback? _onError;

  static String _lang(AppLocale l) => l == AppLocale.ar ? 'ar-EG' : 'en-US';

  @override
  set onDone(VoidCallback? callback) => _onDone = callback;

  @override
  set onError(VoidCallback? callback) => _onError = callback;

  @override
  Future<bool> isLanguageAvailable(AppLocale locale) async {
    try {
      final r = await _tts.isLanguageAvailable(_lang(locale));
      if (r == true) return true;
      // Some engines only expose the generic language code.
      return await _tts.isLanguageAvailable(locale.code) == true;
    } on Object {
      return true; // Unknown: try anyway and report errors via onError.
    }
  }

  @override
  Future<void> speak(String text, {required AppLocale locale, required double rate}) async {
    await _tts.setLanguage(_lang(locale));
    // flutter_tts rate: 0.5 ≈ normal speech on Android/iOS.
    await _tts.setSpeechRate((0.5 * rate).clamp(0.1, 1.0));
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async => _tts.stop();
}

/// Splits narration into sentences so TTS can pause/resume at sentence
/// boundaries (platform TTS cannot resume mid-utterance on Android).
List<String> splitSentences(String text) {
  final parts = text
      .split(RegExp(r'(?<=[.!?؟。])\s+|\n+'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  return parts.isEmpty && text.trim().isNotEmpty ? [text.trim()] : parts;
}
