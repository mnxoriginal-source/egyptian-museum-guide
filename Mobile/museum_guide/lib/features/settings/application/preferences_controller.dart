import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../core/storage/local_cache.dart';

@immutable
class Preferences {
  const Preferences({
    this.locale = AppLocale.ar,
    this.themeMode = ThemeMode.system,
    this.textScale = 1.0,
    this.highContrast = false,
    this.reduceMotion = false,
    this.narrationEnabled = true,
    this.audioDescriptions = false,
  });

  factory Preferences.fromJson(Map<String, dynamic> j) => Preferences(
        locale: AppLocale.fromCode(j['locale'] as String?),
        themeMode: ThemeMode.values.firstWhere((m) => m.name == j['theme'], orElse: () => ThemeMode.system),
        textScale: ((j['text_scale'] as num?)?.toDouble() ?? 1.0).clamp(minTextScale, maxTextScale),
        highContrast: j['high_contrast'] == true,
        reduceMotion: j['reduce_motion'] == true,
        narrationEnabled: j['narration'] != false,
        audioDescriptions: j['audio_descriptions'] == true,
      );

  static const minTextScale = 0.85;
  static const maxTextScale = 1.6;

  /// Arabic first, matching the original guide.
  final AppLocale locale;
  final ThemeMode themeMode;
  final double textScale;
  final bool highContrast;
  final bool reduceMotion;
  final bool narrationEnabled;
  final bool audioDescriptions;

  Preferences copyWith({
    AppLocale? locale,
    ThemeMode? themeMode,
    double? textScale,
    bool? highContrast,
    bool? reduceMotion,
    bool? narrationEnabled,
    bool? audioDescriptions,
  }) =>
      Preferences(
        locale: locale ?? this.locale,
        themeMode: themeMode ?? this.themeMode,
        textScale: (textScale ?? this.textScale).clamp(minTextScale, maxTextScale),
        highContrast: highContrast ?? this.highContrast,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        narrationEnabled: narrationEnabled ?? this.narrationEnabled,
        audioDescriptions: audioDescriptions ?? this.audioDescriptions,
      );

  Map<String, dynamic> toJson() => {
        'locale': locale.code,
        'theme': themeMode.name,
        'text_scale': textScale,
        'high_contrast': highContrast,
        'reduce_motion': reduceMotion,
        'narration': narrationEnabled,
        'audio_descriptions': audioDescriptions,
      };
}

class PreferencesController extends Notifier<Preferences> {
  LocalCache get _cache => ref.read(localCacheProvider);

  @override
  Preferences build() {
    final json = ref.watch(localCacheProvider).readJson(LocalCache.preferencesKey);
    return json == null ? const Preferences() : Preferences.fromJson(json);
  }

  void update(Preferences Function(Preferences) change) {
    state = change(state);
    _cache.writeJson(LocalCache.preferencesKey, state.toJson());
  }

  void toggleLocale() =>
      update((p) => p.copyWith(locale: p.locale == AppLocale.ar ? AppLocale.en : AppLocale.ar));
}

final preferencesProvider = NotifierProvider<PreferencesController, Preferences>(PreferencesController.new);
