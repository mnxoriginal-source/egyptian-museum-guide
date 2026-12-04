import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Non-sensitive local persistence: catalog snapshot, favorites, progress,
/// preferences and the offline sync queue. Never store tokens here.
class LocalCache {
  LocalCache(this._prefs);

  final SharedPreferences _prefs;

  static const catalogKey = 'cache.catalog.v1';
  static const mapKey = 'cache.map.v1';
  static const favoritesKey = 'local.favorites.v1';
  static const favoritesQueueKey = 'local.favorites.queue.v1';
  static const visitedKey = 'local.visited.v1';
  static const recentKey = 'local.recent.v1';
  static const recentSearchesKey = 'local.recent_searches.v1';
  static const journeyKey = 'local.journey.v1';
  static const journeysCompletedKey = 'local.journeys_completed.v1';
  static const preferencesKey = 'local.preferences.v1';
  static const downloadsKey = 'local.audio_downloads.v1';
  static const serverUrlKey = 'local.server_url.v1';

  Map<String, dynamic>? readJson(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> writeJson(String key, Map<String, dynamic> value) =>
      _prefs.setString(key, jsonEncode(value));

  List<String> readList(String key) => _prefs.getStringList(key) ?? const [];

  Future<void> writeList(String key, List<String> value) => _prefs.setStringList(key, value);

  int readInt(String key) => _prefs.getInt(key) ?? 0;

  Future<void> writeInt(String key, int value) => _prefs.setInt(key, value);

  String? readString(String key) => _prefs.getString(key);

  Future<void> writeString(String key, String value) => _prefs.setString(key, value);

  Future<void> remove(String key) => _prefs.remove(key);
}
