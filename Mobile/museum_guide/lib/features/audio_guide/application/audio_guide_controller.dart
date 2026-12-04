import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_strings.dart';
import '../../../shared/models/artifact.dart';
import '../../settings/application/preferences_controller.dart';
import '../data/audio_downloads.dart';
import '../data/audio_engines.dart';

enum NarrationMode { recorded, tts }

enum PlaybackStatus { idle, loading, playing, paused, completed, error }

@immutable
class AudioGuideState {
  const AudioGuideState({
    this.artifactId,
    this.language = AppLocale.ar,
    this.mode,
    this.status = PlaybackStatus.idle,
    this.position = Duration.zero,
    this.duration,
    this.speed = 1.0,
    this.sentenceIndex = 0,
    this.sentenceCount = 0,
    this.errorNarrationOff = false,
    this.downloadedUrls = const {},
    this.downloading = const {},
  });

  final String? artifactId;
  final AppLocale language;
  final NarrationMode? mode;
  final PlaybackStatus status;
  final Duration position;
  final Duration? duration;
  final double speed;
  final int sentenceIndex;
  final int sentenceCount;
  final bool errorNarrationOff;
  final Set<String> downloadedUrls;
  final Set<String> downloading;

  double get progress {
    if (mode == NarrationMode.tts) return sentenceCount == 0 ? 0 : sentenceIndex / sentenceCount;
    final d = duration;
    if (d == null || d.inMilliseconds == 0) return 0;
    return (position.inMilliseconds / d.inMilliseconds).clamp(0, 1).toDouble();
  }

  bool isFor(String id) => artifactId == id;

  AudioGuideState copyWith({
    String? artifactId,
    AppLocale? language,
    NarrationMode? mode,
    PlaybackStatus? status,
    Duration? position,
    Duration? duration,
    double? speed,
    int? sentenceIndex,
    int? sentenceCount,
    bool? errorNarrationOff,
    Set<String>? downloadedUrls,
    Set<String>? downloading,
  }) =>
      AudioGuideState(
        artifactId: artifactId ?? this.artifactId,
        language: language ?? this.language,
        mode: mode ?? this.mode,
        status: status ?? this.status,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        speed: speed ?? this.speed,
        sentenceIndex: sentenceIndex ?? this.sentenceIndex,
        sentenceCount: sentenceCount ?? this.sentenceCount,
        errorNarrationOff: errorNarrationOff ?? false,
        downloadedUrls: downloadedUrls ?? this.downloadedUrls,
        downloading: downloading ?? this.downloading,
      );
}

final audioEngineProvider = Provider<AudioEngine>((ref) {
  final engine = JustAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});
final speechEngineProvider = Provider<SpeechEngine>((ref) => FlutterTtsEngine());
final audioDownloadsProvider = Provider<AudioDownloads>((ref) => FileAudioDownloads());

/// One narration at a time across the app (moving to another artifact stops the previous one).
class AudioGuideController extends Notifier<AudioGuideState> {
  final _subs = <StreamSubscription<Object?>>[];
  List<String> _sentences = const [];

  AudioEngine get _audio => ref.read(audioEngineProvider);
  SpeechEngine get _tts => ref.read(speechEngineProvider);

  @override
  AudioGuideState build() {
    final audio = ref.watch(audioEngineProvider);
    final tts = ref.watch(speechEngineProvider);
    _subs
      ..add(audio.position.listen((p) {
        if (state.mode == NarrationMode.recorded) state = state.copyWith(position: p);
      }))
      ..add(audio.completed.listen((done) {
        if (done && state.mode == NarrationMode.recorded) state = state.copyWith(status: PlaybackStatus.completed);
      }));
    tts.onDone = _onSentenceDone;
    tts.onError = () => state = state.copyWith(status: PlaybackStatus.error);
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
      tts.onDone = null;
      tts.onError = null;
    });
    return AudioGuideState(language: ref.read(preferencesProvider).locale);
  }

  Future<void> refreshDownloads(Artifact artifact) async {
    final downloads = ref.read(audioDownloadsProvider);
    final urls = {...state.downloadedUrls};
    for (final g in artifact.audioGuides) {
      final url = g.audioUrl;
      if (url != null && await downloads.localPath(url) != null) urls.add(url);
    }
    state = state.copyWith(downloadedUrls: urls);
  }

  Future<void> play(Artifact artifact, {AppLocale? language}) async {
    if (!ref.read(preferencesProvider).narrationEnabled) {
      state = state.copyWith(errorNarrationOff: true);
      return;
    }
    final lang = language ?? state.language;
    if (state.isFor(artifact.id) && state.language == lang && state.status == PlaybackStatus.paused) {
      return resume();
    }
    await stop();
    final guide = artifact.audioFor(lang);
    final url = guide?.audioUrl;
    state = AudioGuideState(
      artifactId: artifact.id,
      language: lang,
      speed: state.speed,
      status: PlaybackStatus.loading,
      mode: url != null ? NarrationMode.recorded : NarrationMode.tts,
      downloadedUrls: state.downloadedUrls,
    );
    try {
      if (url != null) {
        final local = await ref.read(audioDownloadsProvider).localPath(url);
        final duration = await _audio.load(local ?? url, isFile: local != null);
        await _audio.setSpeed(state.speed);
        state = state.copyWith(duration: duration, status: PlaybackStatus.playing);
        await _audio.play();
      } else {
        final text = (guide != null && guide.transcript.trim().isNotEmpty)
            ? guide.transcript
            : (lang == AppLocale.ar ? artifact.descriptionAr : artifact.descriptionEn);
        _sentences = splitSentences(text);
        state = state.copyWith(sentenceIndex: 0, sentenceCount: _sentences.length, status: PlaybackStatus.playing);
        await _speakCurrent();
      }
    } on Object catch (e) {
      debugPrint('audio guide error: $e');
      state = state.copyWith(status: PlaybackStatus.error);
    }
  }

  Future<void> _speakCurrent() async {
    if (state.sentenceIndex >= _sentences.length) {
      state = state.copyWith(status: PlaybackStatus.completed);
      return;
    }
    await _tts.speak(_sentences[state.sentenceIndex], locale: state.language, rate: state.speed);
  }

  void _onSentenceDone() {
    if (state.mode != NarrationMode.tts || state.status != PlaybackStatus.playing) return;
    state = state.copyWith(sentenceIndex: state.sentenceIndex + 1);
    _speakCurrent();
  }

  Future<void> pause() async {
    if (state.status != PlaybackStatus.playing) return;
    state = state.copyWith(status: PlaybackStatus.paused);
    if (state.mode == NarrationMode.recorded) {
      await _audio.pause();
    } else {
      await _tts.stop(); // resumes from the start of the current sentence
    }
  }

  Future<void> resume() async {
    if (state.status != PlaybackStatus.paused) return;
    state = state.copyWith(status: PlaybackStatus.playing);
    if (state.mode == NarrationMode.recorded) {
      await _audio.play();
    } else {
      await _speakCurrent();
    }
  }

  Future<void> stop() async {
    final mode = state.mode;
    state = state.copyWith(status: PlaybackStatus.idle, position: Duration.zero, sentenceIndex: 0);
    if (mode == NarrationMode.recorded) await _audio.stop();
    if (mode == NarrationMode.tts) await _tts.stop();
  }

  Future<void> setSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    if (state.mode == NarrationMode.recorded) await _audio.setSpeed(speed);
  }

  void setLanguage(AppLocale language) {
    if (language == state.language) return;
    stop();
    state = state.copyWith(language: language);
  }

  Future<bool> download(String url) async {
    state = state.copyWith(downloading: {...state.downloading, url});
    try {
      await ref.read(audioDownloadsProvider).download(url);
      state = state.copyWith(downloadedUrls: {...state.downloadedUrls, url}, downloading: {...state.downloading}..remove(url));
      return true;
    } on Object {
      state = state.copyWith(downloading: {...state.downloading}..remove(url));
      return false;
    }
  }

  Future<void> removeDownload(String url) async {
    await ref.read(audioDownloadsProvider).remove(url);
    state = state.copyWith(downloadedUrls: {...state.downloadedUrls}..remove(url));
  }
}

final audioGuideProvider = NotifierProvider<AudioGuideController, AudioGuideState>(AudioGuideController.new);
