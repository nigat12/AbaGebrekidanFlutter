import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/sermon.dart';

/// Persists user state (progress, favourites, downloads, preferences, notifications).
class LocalStore {
  LocalStore._(this._prefs);

  final SharedPreferences _prefs;

  static const _kProgress = 'progress.v1';
  static const _kFavourites = 'favourites.v1';
  static const _kDownloads = 'downloads.v1';
  static const _kHistory = 'history.v1';
  static const _kRecentSearch = 'search.recent.v1';
  static const _kLanguage = 'pref.language.v1';
  static const _kThemeMode = 'pref.themeMode.v1';
  static const _kPreferVideo = 'pref.preferVideo.v1';
  static const _kAutoResume = 'pref.autoResume.v1';
  static const _kWifiOnly = 'pref.wifiOnly.v1';
  static const _kDownloadQuality = 'pref.downloadQuality.v1';
  static const _kSeeded = 'pref.seeded.v1';
  static const _kPushEnabled = 'pref.pushEnabled.v1';
  static const _kPushTopics = 'pref.pushTopics.v1';
  static const _kAdsOnlyEnglish = 'pref.adsOnlyEnglish.v1';

  static Future<LocalStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStore._(prefs);
  }

  // ------------------------------------------------------------ progress ----

  Map<String, PlaybackProgress> readProgress() {
    return _readMap(_kProgress, (json) => PlaybackProgress.fromJson(json));
  }

  Future<void> writeProgress(Map<String, PlaybackProgress> value) {
    return _writeMap(_kProgress, value.map((k, v) => MapEntry(k, v.toJson())));
  }

  // ---------------------------------------------------------- favourites ----

  Set<String> readFavourites() {
    final raw = _prefs.getString(_kFavourites);
    if (raw == null) return <String>{};
    try {
      final list = json.decode(raw);
      if (list is List) return list.map((e) => e.toString()).toSet();
    } catch (_) {}
    return <String>{};
  }

  Future<void> writeFavourites(Set<String> value) {
    return _prefs.setString(_kFavourites, json.encode(value.toList()));
  }

  // ----------------------------------------------------------- downloads ----

  Map<String, DownloadRecord> readDownloads() {
    return _readMap(_kDownloads, (json) => DownloadRecord.fromJson(json));
  }

  Future<void> writeDownloads(Map<String, DownloadRecord> value) {
    return _writeMap(_kDownloads, value.map((k, v) => MapEntry(k, v.toJson())));
  }

  // ------------------------------------------------------------- history ----

  List<String> readHistory() {
    final raw = _prefs.getString(_kHistory);
    if (raw == null) return const [];
    try {
      final list = json.decode(raw);
      if (list is List) return list.map((e) => e.toString()).toList();
    } catch (_) {}
    return const [];
  }

  Future<void> writeHistory(List<String> value) {
    return _prefs.setString(_kHistory, json.encode(value));
  }

  List<String> readRecentSearches() {
    final raw = _prefs.getString(_kRecentSearch);
    if (raw == null) return const [];
    try {
      final list = json.decode(raw);
      if (list is List) return list.map((e) => e.toString()).toList();
    } catch (_) {}
    return const [];
  }

  Future<void> writeRecentSearches(List<String> value) {
    return _prefs.setString(_kRecentSearch, json.encode(value));
  }

  // --------------------------------------------------------- preferences ----

  String? readLanguage() => _prefs.getString(_kLanguage);
  Future<void> writeLanguage(String code) => _prefs.setString(_kLanguage, code);

  String readThemeMode() => _prefs.getString(_kThemeMode) ?? 'system';
  Future<void> writeThemeMode(String mode) => _prefs.setString(_kThemeMode, mode);

  bool readPreferVideo() => _prefs.getBool(_kPreferVideo) ?? true;
  Future<void> writePreferVideo(bool v) => _prefs.setBool(_kPreferVideo, v);

  bool readAutoResume() => _prefs.getBool(_kAutoResume) ?? true;
  Future<void> writeAutoResume(bool v) => _prefs.setBool(_kAutoResume, v);

  bool readWifiOnly() => _prefs.getBool(_kWifiOnly) ?? false;
  Future<void> writeWifiOnly(bool v) => _prefs.setBool(_kWifiOnly, v);

  String readDownloadQuality() => _prefs.getString(_kDownloadQuality) ?? 'video';
  Future<void> writeDownloadQuality(String v) => _prefs.setString(_kDownloadQuality, v);

  bool readSeeded() => _prefs.getBool(_kSeeded) ?? false;
  Future<void> writeSeeded(bool v) => _prefs.setBool(_kSeeded, v);

  bool? readPushEnabled() => _prefs.getBool(_kPushEnabled);
  Future<void> writePushEnabled(bool v) => _prefs.setBool(_kPushEnabled, v);

  Set<String>? readPushTopics() {
    final raw = _prefs.getString(_kPushTopics);
    if (raw == null) return null;
    try {
      final list = json.decode(raw);
      if (list is List) return list.map((e) => e.toString()).toSet();
    } catch (_) {}
    return null;
  }

  Future<void> writePushTopics(Set<String> topics) {
    return _prefs.setString(_kPushTopics, json.encode(topics.toList()));
  }

  bool? readAdsOnlyInEnglish() => _prefs.getBool(_kAdsOnlyEnglish);
  Future<void> writeAdsOnlyInEnglish(bool v) => _prefs.setBool(_kAdsOnlyEnglish, v);

  // --------------------------------------------------------------- utils ----

  Map<String, T> _readMap<T>(String key, T Function(Map<String, dynamic>) parse) {
    final raw = _prefs.getString(key);
    if (raw == null) return <String, T>{};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        final out = <String, T>{};
        decoded.forEach((k, v) {
          if (v is Map) out[k.toString()] = parse(Map<String, dynamic>.from(v));
        });
        return out;
      }
    } catch (_) {}
    return <String, T>{};
  }

  Future<void> _writeMap(String key, Map<String, dynamic> value) {
    return _prefs.setString(key, json.encode(value));
  }

  Future<void> clearAll() async {
    await _prefs.remove(_kProgress);
    await _prefs.remove(_kFavourites);
    await _prefs.remove(_kDownloads);
    await _prefs.remove(_kHistory);
    await _prefs.remove(_kRecentSearch);
  }
}
