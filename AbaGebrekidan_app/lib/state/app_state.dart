import 'dart:async';

import 'package:flutter/material.dart';

import '../data/local_store.dart';
import '../data/media_resolver.dart';
import '../data/sibkets_repository.dart';
import '../i18n/app_strings.dart';
import '../models/sermon.dart';

/// Global, coarse-grained application state connected to your remote PHP API.
class AppState extends ChangeNotifier {
  AppState({
    required SibketsRepository repository,
    required LocalStore store,
    required this.mediaResolver,
  })  : _repository = repository,
        _store = store;

  final SibketsRepository _repository;
  final LocalStore _store;
  final MediaResolver mediaResolver;

  // ------------------------------------------------------------- library ----

  bool _loading = true;
  bool _ready = false;
  Object? _error;
  String? _errorDetails;

  SibketsPayload? _payload;
  final Map<String, Sermon> _byId = {};
  final Map<String, Series> _seriesById = {};
  final Map<String, SermonCategory> _categoryById = {};

  bool get isLoading => _loading;
  bool get isReady => _ready;
  bool get hasError => _error != null;
  String? get errorDetails => _errorDetails;
  String get errorTitle => _error?.toString() ?? '';

  List<Sermon> get allSermons => _payload?.sermons ?? const [];
  List<Series> get seriesList => _payload?.series ?? const [];
  List<SermonCategory> get categories => _payload?.categories ?? const [];
  List<HomeSection> get homeSections => _payload?.homeSections ?? const [];
  SpeakerInfo? get speaker => _payload?.speaker;
  String get payloadVersion => _payload?.version ?? '2.0.0';

  AdConfig _adConfig = const AdConfig();
  AdConfig get adConfig => _adConfig;
  NotificationConfig get notificationConfig =>
      _payload?.notificationConfig ?? const NotificationConfig();

  Sermon? sermonById(String id) => _byId[id];
  Series? seriesById(String? id) => id == null ? null : _seriesById[id];
  SermonCategory? categoryById(String id) => _categoryById[id];

  /// Resolves the ordered list of sermons for a custom `HomeSection`.
  List<Sermon> sermonsForHomeSection(HomeSection section) {
    final out = <Sermon>[];
    for (final id in section.itemIds) {
      final s = _byId[id];
      if (s != null) out.add(s);
    }
    return out;
  }

  /// Parses any hex color string into a Flutter `Color`.
  Color parseHexColor(String hexString, {Color fallback = const Color(0xFFE0A93F)}) {
    final hex = hexString.replaceAll('#', '').trim();
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return fallback;
    return Color(0xFF000000 | value);
  }

  // --------------------------------------------------------- preferences ----

  AppLanguage _language = AppLanguage.amharic;
  ThemeMode _themeMode = ThemeMode.system;
  bool _preferVideo = true;
  bool _autoResume = true;
  bool _wifiOnly = false;
  String _downloadQuality = 'video';

  AppLanguage get language => _language;
  bool get isAmharic => _language == AppLanguage.amharic;
  AppStrings get strings => AppStrings(_language);
  ThemeMode get themeMode => _themeMode;
  bool get preferVideo => _preferVideo;
  bool get autoResume => _autoResume;
  bool get wifiOnly => _wifiOnly;
  String get downloadQuality => _downloadQuality;

  MediaKind preferredKind(Sermon sermon) {
    if (_preferVideo && sermon.hasVideo) return MediaKind.video;
    if (sermon.hasAudio) return MediaKind.audio;
    return sermon.defaultKind;
  }

  String text(L10nText value) => value(_language.code);
  String asset(L10nAsset value) => value(_language.code);

  // ------------------------------------------------------------ progress ----

  final Map<String, PlaybackProgress> _progress = {};
  PlaybackProgress? progressFor(String sermonId) => _progress[sermonId];

  List<Sermon> get continueListening {
    final items = _progress.values
        .where((p) => p.isMeaningful && _byId.containsKey(p.sermonId))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items.map((p) => _byId[p.sermonId]!).toList(growable: false);
  }

  List<Sermon> get listenAgain {
    final items = _progress.values
        .where((p) => p.isFinished && _byId.containsKey(p.sermonId))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items.map((p) => _byId[p.sermonId]!).toList(growable: false);
  }

  Sermon? get lastUnfinished {
    final list = continueListening;
    return list.isEmpty ? null : list.first;
  }

  // ------------------------------------------------------------- history ----

  List<String> _history = const [];
  List<String> get history => List.unmodifiable(_history);
  List<Sermon> get recentlyPlayed {
    final out = <Sermon>[];
    for (final id in _history) {
      final s = _byId[id];
      if (s != null && !out.any((e) => e.id == id)) out.add(s);
      if (out.length >= 12) break;
    }
    return out;
  }

  final List<String> _recentSearches = [];
  List<String> get recentSearches => List.unmodifiable(_recentSearches);

  // ---------------------------------------------------------- favourites ----

  final Set<String> _favourites = {};
  Set<String> get favouriteIds => Set.unmodifiable(_favourites);
  bool isFavourite(String id) => _favourites.contains(id);
  List<Sermon> get favouriteSermons =>
      allSermons.where((s) => _favourites.contains(s.id)).toList(growable: false);

  // ----------------------------------------------------------- downloads ----

  final Map<String, DownloadRecord> _downloads = {};
  Map<String, DownloadRecord> get downloads => Map.unmodifiable(_downloads);

  DownloadRecord? downloadFor(String sermonId, MediaKind kind) =>
      _downloads['${sermonId}_${kind.name}'];

  bool isDownloaded(String sermonId, [MediaKind? kind]) {
    if (kind != null) return _downloads.containsKey('${sermonId}_${kind.name}');
    return _downloads.containsKey('${sermonId}_audio') ||
        _downloads.containsKey('${sermonId}_video');
  }

  bool isDownloadedPartly(String sermonId) {
    final hasAudio = _downloads.containsKey('${sermonId}_audio');
    final hasVideo = _downloads.containsKey('${sermonId}_video');
    return hasAudio || hasVideo;
  }

  int get totalDownloadBytes =>
      _downloads.values.fold(0, (sum, record) => sum + record.bytes);

  List<Sermon> get downloadedSermons {
    final ids = <String>{};
    for (final record in _downloads.values) {
      ids.add(record.sermonId);
    }
    final list = ids.map((id) => _byId[id]).whereType<Sermon>().toList();
    list.sort((a, b) {
      final ar = _downloads['${a.id}_video'] ?? _downloads['${a.id}_audio'];
      final br = _downloads['${b.id}_video'] ?? _downloads['${b.id}_audio'];
      return (br?.completedAt ?? DateTime(0)).compareTo(ar?.completedAt ?? DateTime(0));
    });
    return list;
  }

  final Map<String, DownloadJob> _jobs = {};
  Map<String, DownloadJob> get activeJobs => Map.unmodifiable(_jobs);

  DownloadJob? jobFor(String sermonId, MediaKind kind) => _jobs['${sermonId}_${kind.name}'];

  // -------------------------------------------------------------- explore ----

  List<Sermon> get featuredSermons =>
      allSermons.where((s) => s.flags.featured).toList(growable: false);

  List<Sermon> latestSermons({int limit = 12}) {
    final list = [...allSermons]..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return list.take(limit).toList(growable: false);
  }

  List<Sermon> popularSermons({int limit = 12}) {
    final list = [...allSermons]..sort((a, b) => b.stats.playCount.compareTo(a.stats.playCount));
    return list.take(limit).toList(growable: false);
  }

  List<Sermon> sermonsInSeries(String seriesId) {
    final list = allSermons.where((s) => s.seriesId == seriesId).toList()
      ..sort((a, b) => a.publishedAt.compareTo(b.publishedAt));
    return list;
  }

  Color seriesAccent(Series series) => parseHexColor(series.accentHex);

  List<Sermon> sermonsInCategory(String categoryId) =>
      allSermons.where((s) => s.categoryIds.contains(categoryId)).toList(growable: false);

  List<Sermon> recommendations({String? seedId, int limit = 10}) {
    final seed = seedId == null ? null : _byId[seedId];
    final heard = _history.toSet();
    final scores = <String, double>{};

    for (final sermon in allSermons) {
      if (sermon.id == seedId) continue;
      var score = 0.0;

      if (seed != null) {
        score += seed.categoryIds.where(sermon.categoryIds.contains).length * 3.0;
        if (seed.seriesId == sermon.seriesId) score += 2.0;
        final seedTags = seed.tags(_language.code).toSet();
        score += sermon.tags(_language.code).where(seedTags.contains).length * 2.0;
      }

      if (_downloads.keys.any((k) => k.startsWith(sermon.id))) score += 0.6;
      if (heard.contains(sermon.id)) score -= 4.0;

      score += sermon.stats.playCount / 40000.0;
      if (sermon.flags.featured) score += 0.4;
      scores[sermon.id] = score;
    }

    final ranked = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final out = ranked.map((e) => _byId[e.key]).whereType<Sermon>().take(limit).toList();
    if (out.length < limit) {
      for (final fallback in popularSermons(limit: limit * 2)) {
        if (out.length >= limit) break;
        if (out.any((s) => s.id == fallback.id) || fallback.id == seedId) continue;
        out.add(fallback);
      }
    }
    return out;
  }

  List<Sermon> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final results = <MapEntry<Sermon, int>>[];

    for (final sermon in allSermons) {
      var score = 0;
      final titleAm = sermon.title.am.toLowerCase();
      final titleEn = sermon.title.en.toLowerCase();
      if (titleAm.startsWith(q) || titleEn.startsWith(q)) score += 12;
      if (titleAm.contains(q) || titleEn.contains(q)) score += 8;
      if (sermon.description.am.toLowerCase().contains(q) ||
          sermon.description.en.toLowerCase().contains(q)) {
        score += 4;
      }
      if (sermon.tags.am.any((t) => t.toLowerCase().contains(q)) ||
          sermon.tags.en.any((t) => t.toLowerCase().contains(q))) {
        score += 5;
      }
      final series = _seriesById[sermon.seriesId];
      if (series != null &&
          (series.name.am.toLowerCase().contains(q) || series.name.en.toLowerCase().contains(q))) {
        score += 3;
      }
      for (final catId in sermon.categoryIds) {
        final cat = _categoryById[catId];
        if (cat != null &&
            (cat.name.am.toLowerCase().contains(q) || cat.name.en.toLowerCase().contains(q))) {
          score += 2;
        }
      }
      if (score > 0) results.add(MapEntry(sermon, score));
    }

    results.sort((a, b) {
      final byScore = b.value.compareTo(a.value);
      if (byScore != 0) return byScore;
      return b.key.publishedAt.compareTo(a.key.publishedAt);
    });
    return results.map((e) => e.key).toList(growable: false);
  }

  // ------------------------------------------------------------- lifecycle ----

  Future<void> bootstrap() async {
    _loading = true;
    _error = null;
    _errorDetails = null;
    notifyListeners();

    try {
      await _loadPreferences();
      await _loadPersistedState();
      final payload = await _repository.loadCatalogue();
      _payload = payload;
      _byId.clear();
      _seriesById.clear();
      _categoryById.clear();
      for (final sermon in payload.sermons) {
        _byId[sermon.id] = sermon;
      }
      for (final series in payload.series) {
        _seriesById[series.id] = series;
      }
      for (final category in payload.categories) {
        _categoryById[category.id] = category;
      }
      final savedOnlyEnglish = _store.readAdsOnlyInEnglish();
      _adConfig = savedOnlyEnglish != null
          ? payload.adConfig.copyWith(onlyInEnglish: savedOnlyEnglish)
          : payload.adConfig;

      _ready = true;
      _loading = false;
      notifyListeners();
    } catch (e) {
      _error = e is CatalogueException
          ? e.message
          : 'Something went wrong while loading the sermons.';
      _errorDetails = e is CatalogueException ? e.details : '$e';
      _ready = false;
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> retry() => bootstrap();

  Future<void> _loadPreferences() async {
    _language = AppLanguage.fromCode(_store.readLanguage());
    _themeMode = switch (_store.readThemeMode()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _preferVideo = _store.readPreferVideo();
    _autoResume = _store.readAutoResume();
    _wifiOnly = _store.readWifiOnly();
    _downloadQuality = _store.readDownloadQuality();
    _favourites
      ..clear()
      ..addAll(_store.readFavourites());
    _history = List<String>.from(_store.readHistory());
    _recentSearches
      ..clear()
      ..addAll(_store.readRecentSearches());
  }

  Future<void> _loadPersistedState() async {
    final progress = _store.readProgress();
    _progress
      ..clear()
      ..addAll(progress);
    final downloads = _store.readDownloads();
    _downloads
      ..clear()
      ..addAll(downloads);
  }

  // ---------------------------------------------------------------- setters ----

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;
    _language = language;
    notifyListeners();
    await _store.writeLanguage(language.code);
  }

  Future<void> toggleLanguage() =>
      setLanguage(_language == AppLanguage.amharic ? AppLanguage.english : AppLanguage.amharic);

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _store.writeThemeMode(mode.name);
  }

  Future<void> setPreferVideo(bool value) async {
    _preferVideo = value;
    notifyListeners();
    await _store.writePreferVideo(value);
  }

  Future<void> setAutoResume(bool value) async {
    _autoResume = value;
    notifyListeners();
    await _store.writeAutoResume(value);
  }

  Future<void> setWifiOnly(bool value) async {
    _wifiOnly = value;
    notifyListeners();
    await _store.writeWifiOnly(value);
  }

  Future<void> setDownloadQuality(String value) async {
    _downloadQuality = value;
    notifyListeners();
    await _store.writeDownloadQuality(value);
  }

  Future<void> setAdsOnlyInEnglish(bool value) async {
    _adConfig = _adConfig.copyWith(onlyInEnglish: value);
    notifyListeners();
    await _store.writeAdsOnlyInEnglish(value);
  }

  // ------------------------------------------------------------- progress ----

  void recordProgress({
    required String sermonId,
    required int positionSeconds,
    required int durationSeconds,
    required MediaKind kind,
    bool completed = false,
  }) {
    final sermon = _byId[sermonId];
    final effectiveDuration = durationSeconds > 0
        ? durationSeconds
        : (sermon?.durationSeconds ?? 0);
    final clamped =
    positionSeconds.clamp(0, effectiveDuration == 0 ? positionSeconds : effectiveDuration);

    _progress[sermonId] = PlaybackProgress(
      sermonId: sermonId,
      positionSeconds: clamped,
      durationSeconds: effectiveDuration,
      kind: kind,
      updatedAt: DateTime.now(),
      completed: completed || (effectiveDuration > 0 && clamped / effectiveDuration >= 0.98),
    );
    notifyListeners();
    unawaited(_persistProgress());
  }

  void markCompleted(String sermonId, MediaKind kind) {
    final existing = _progress[sermonId];
    final sermon = _byId[sermonId];
    recordProgress(
      sermonId: sermonId,
      positionSeconds: sermon?.durationSeconds ?? existing?.durationSeconds ?? 0,
      durationSeconds: sermon?.durationSeconds ?? existing?.durationSeconds ?? 0,
      kind: kind,
      completed: true,
    );
  }

  void clearProgress(String sermonId) {
    _progress.remove(sermonId);
    notifyListeners();
    unawaited(_persistProgress());
  }

  Future<void> _persistProgress() => _store.writeProgress(_progress);

  // -------------------------------------------------------------- history ----

  void recordListen(String sermonId) {
    _history = [sermonId, ..._history.where((id) => id != sermonId)].take(40).toList();
    notifyListeners();
    unawaited(_persistHistory());
    unawaited(_repository.recordPlayOnServer(sermonId));
  }

  Future<void> _persistHistory() => _store.writeHistory(_history);

  Future<void> clearHistory() async {
    _history = const [];
    _progress.clear();
    notifyListeners();
    await _store.writeHistory(_history);
    await _store.writeProgress(_progress);
  }

  void rememberSearch(String query) {
    final q = query.trim();
    if (q.length < 2) return;
    _recentSearches.removeWhere((e) => e.toLowerCase() == q.toLowerCase());
    _recentSearches.insert(0, q);
    if (_recentSearches.length > 8) _recentSearches.removeRange(8, _recentSearches.length);
    notifyListeners();
    unawaited(_store.writeRecentSearches(_recentSearches));
  }

  Future<void> clearRecentSearches() async {
    _recentSearches.clear();
    notifyListeners();
    await _store.writeRecentSearches(_recentSearches);
  }

  // ----------------------------------------------------------- favourites ----

  bool toggleFavourite(String sermonId) {
    final added = !_favourites.contains(sermonId);
    if (added) {
      _favourites.add(sermonId);
    } else {
      _favourites.remove(sermonId);
    }
    notifyListeners();
    unawaited(_persistFavourites());
    return added;
  }

  Future<void> _persistFavourites() => _store.writeFavourites(_favourites);

  // ------------------------------------------------------------ downloads ----

  DownloadJob startDownload(Sermon sermon, MediaKind kind, {bool paced = true}) {
    final key = '${sermon.id}_${kind.name}';
    final existing = _jobs[key];
    if (existing != null && !existing.isFinished) return existing;

    final job = DownloadJob(sermonId: sermon.id, kind: kind);
    _jobs[key] = job;
    notifyListeners();

    () async {
      try {
        final track = sermon.trackFor(kind);
        if (track == null) throw StateError('missing track');
        final path = await mediaResolver.downloadPath(sermon.id, kind, track.fileExtension);
        job.path = path;
        await for (final progress
        in mediaResolver.download(sermon, kind, targetPath: path, paced: paced)) {
          if (progress.isFailure) {
            job.fail(progress.error ?? 'Download failed');
            break;
          }
          job.update(progress);
          if (progress.done) {
            final record = DownloadRecord(
              sermonId: sermon.id,
              kind: kind,
              localPath: path,
              bytes: progress.total,
              completedAt: DateTime.now(),
            );
            _downloads[record.key] = record;
            unawaited(_store.writeDownloads(_downloads));
            unawaited(_repository.recordDownloadOnServer(sermon.id));
            job.finish();
            break;
          }
        }
      } catch (e) {
        job.fail('Could not download this sermon.');
      } finally {
        Future<void>.delayed(const Duration(seconds: 3), () {
          if (identical(_jobs[key], job) && job.isFinished) {
            _jobs.remove(key);
            notifyListeners();
          }
        });
        notifyListeners();
      }
    }();

    return job;
  }

  Future<void> cancelDownload(String sermonId, MediaKind kind) async {
    final key = '${sermonId}_${kind.name}';
    _jobs.remove(key);
    notifyListeners();
  }

  Future<void> removeDownload(String sermonId, MediaKind kind) async {
    final key = '${sermonId}_${kind.name}';
    final record = _downloads.remove(key);
    notifyListeners();
    await _store.writeDownloads(_downloads);
    if (record != null) {
      await mediaResolver.deleteDownloaded(record.localPath);
    }
  }

  Future<void> removeAllDownloads() async {
    final records = _downloads.values.toList();
    _downloads.clear();
    notifyListeners();
    await _store.writeDownloads(_downloads);
    for (final record in records) {
      await mediaResolver.deleteDownloaded(record.localPath);
    }
  }

  String? localPathFor(String sermonId, MediaKind kind) =>
      _downloads['${sermonId}_${kind.name}']?.localPath;

  MediaKind suggestedDownloadKind(Sermon sermon) {
    if (_downloadQuality == 'audio' && sermon.hasAudio) return MediaKind.audio;
    return sermon.hasVideo ? MediaKind.video : MediaKind.audio;
  }
}

class DownloadJob extends ChangeNotifier {
  DownloadJob({required this.sermonId, required this.kind});

  final String sermonId;
  final MediaKind kind;

  String? path;
  int written = 0;
  int total = 0;
  bool done = false;
  String? error;

  bool get isFinished => done || error != null;
  bool get failed => error != null;
  double get fraction => total <= 0 ? 0 : (written / total).clamp(0.0, 1.0);
  int get percent => (fraction * 100).round();

  void update(DownloadProgress progress) {
    written = progress.written;
    total = progress.total;
    notifyListeners();
  }

  void finish() {
    done = true;
    notifyListeners();
  }

  void fail(String message) {
    error = message;
    notifyListeners();
  }
}
