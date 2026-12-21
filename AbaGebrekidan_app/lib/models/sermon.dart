/// Bilingual value object: every user-facing string in the API payload comes
/// with an `am` and `en` variant, so switching language swaps *all* content
/// (titles, descriptions, tags, thumbnails) — not only the chrome.
class L10nText {
  const L10nText({required this.am, required this.en});

  final String am;
  final String en;

  factory L10nText.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const L10nText(am: '', en: '');
    return L10nText(
      am: (json['am'] ?? json['en'] ?? '').toString(),
      en: (json['en'] ?? json['am'] ?? '').toString(),
    );
  }

  String call(String languageCode) => languageCode == 'am' ? am : en;

  String get fallback => en.isNotEmpty ? en : am;

  bool get isEmpty => am.isEmpty && en.isEmpty;

  Map<String, dynamic> toJson() => {'am': am, 'en': en};
}

class L10nList {
  const L10nList({required this.am, required this.en});

  final List<String> am;
  final List<String> en;

  factory L10nList.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const L10nList(am: [], en: []);
    List<String> read(dynamic v) =>
        v is List ? v.map((e) => e.toString()).toList(growable: false) : <String>[];
    return L10nList(am: read(json['am']), en: read(json['en']));
  }

  List<String> call(String languageCode) =>
      languageCode == 'am' ? (am.isNotEmpty ? am : en) : (en.isNotEmpty ? en : am);

  Map<String, dynamic> toJson() => {'am': am, 'en': en};
}

class L10nAsset {
  const L10nAsset({required this.am, required this.en});

  final String am;
  final String en;

  factory L10nAsset.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const L10nAsset(am: '', en: '');
    return L10nAsset(
      am: (json['am'] ?? json['en'] ?? '').toString(),
      en: (json['en'] ?? json['am'] ?? '').toString(),
    );
  }

  String call(String languageCode) {
    final v = languageCode == 'am' ? am : en;
    if (v.isNotEmpty) return v;
    return en.isNotEmpty ? en : am;
  }

  Map<String, dynamic> toJson() => {'am': am, 'en': en};
}

enum MediaKind { video, audio }

class MediaTrack {
  const MediaTrack({
    required this.url,
    required this.durationSeconds,
    required this.sizeBytes,
    this.videoType,
    this.youtubeVideoId,
    this.youtubeVideoUrl,
    this.mimeType,
    this.height,
    this.bitrateKbps,
  });

  /// Server URL (`https://your-domain.com/...mp4` or `.mp3`) or bundled `asset:assets/...`.
  /// Used for all offline downloads and for audio streaming / video fallback streaming.
  final String url;
  final int durationSeconds;
  final int sizeBytes;
  final String? videoType; // e.g. 'youtube' or 'server'
  final String? youtubeVideoId;
  final String? youtubeVideoUrl;
  final String? mimeType;
  final int? height;
  final int? bitrateKbps;

  bool get isAsset => url.startsWith('asset:');

  String get resolvedUri => isAsset ? url.substring('asset:'.length) : url;

  bool get hasYoutubeStream =>
      (youtubeVideoId != null && youtubeVideoId!.trim().isNotEmpty) ||
          (youtubeVideoUrl != null && youtubeVideoUrl!.trim().isNotEmpty);

  bool get canDownloadFromServer => url.trim().isNotEmpty;

  String get fileExtension {
    final clean = resolvedUri.split('?').first;
    final dot = clean.lastIndexOf('.');
    if (dot == -1 || dot == clean.length - 1) return isAsset ? 'bin' : 'mp4';
    return clean.substring(dot + 1).toLowerCase();
  }

  factory MediaTrack.fromJson(Map<String, dynamic> json) {
    return MediaTrack(
      url: (json['url'] ?? '').toString(),
      durationSeconds: (json['durationSeconds'] as num?)?.round() ?? 0,
      sizeBytes: (json['sizeBytes'] as num?)?.round() ?? 0,
      videoType: json['videoType']?.toString(),
      youtubeVideoId: json['youtubeVideoId']?.toString(),
      youtubeVideoUrl: json['youtubeVideoUrl']?.toString(),
      mimeType: json['mimeType']?.toString(),
      height: (json['height'] as num?)?.round(),
      bitrateKbps: (json['bitrateKbps'] as num?)?.round(),
    );
  }

  Map<String, dynamic> toJson() => {
    'url': url,
    'durationSeconds': durationSeconds,
    'sizeBytes': sizeBytes,
    if (videoType != null) 'videoType': videoType,
    if (youtubeVideoId != null) 'youtubeVideoId': youtubeVideoId,
    if (youtubeVideoUrl != null) 'youtubeVideoUrl': youtubeVideoUrl,
    if (mimeType != null) 'mimeType': mimeType,
    if (height != null) 'height': height,
    if (bitrateKbps != null) 'bitrateKbps': bitrateKbps,
  };
}

class SermonStats {
  const SermonStats({
    required this.playCount,
    required this.downloadCount,
  });

  final int playCount;
  final int downloadCount;

  factory SermonStats.fromJson(Map<String, dynamic> json) => SermonStats(
    playCount: (json['playCount'] as num?)?.round() ?? 0,
    downloadCount: (json['downloadCount'] as num?)?.round() ?? 0,
  );
}

class SermonFlags {
  const SermonFlags({
    required this.featured,
    required this.isNew,
    this.seasonalLock = false,
  });

  final bool featured;
  final bool isNew;
  final bool seasonalLock;

  factory SermonFlags.fromJson(Map<String, dynamic>? json) {
    json ??= const {};
    return SermonFlags(
      featured: json['featured'] == true || json['featured'] == 1,
      isNew: json['new'] == true || json['new'] == 1,
      seasonalLock: json['seasonalLock'] == true || json['seasonalLock'] == 1,
    );
  }
}

class Sermon {
  const Sermon({
    required this.id,
    required this.seriesId,
    required this.categoryIds,
    required this.title,
    required this.description,
    required this.speaker,
    required this.thumbnail,
    required this.tags,
    required this.publishedAt,
    required this.durationSeconds,
    required this.audio,
    required this.video,
    required this.stats,
    required this.flags,
    this.videoType = 'youtube',
    this.youtubeVideoId = '',
    this.youtubeVideoUrl = '',
  });

  final String id;
  final String seriesId;
  final List<String> categoryIds;
  final L10nText title;
  final L10nText description;
  final L10nText speaker;
  final L10nAsset thumbnail;
  final L10nList tags;
  final DateTime publishedAt;
  final int durationSeconds;
  final MediaTrack? audio;
  final MediaTrack? video;
  final SermonStats stats;
  final SermonFlags flags;
  final String videoType;
  final String youtubeVideoId;
  final String youtubeVideoUrl;

  bool get hasVideo => video != null || youtubeVideoId.isNotEmpty;
  bool get hasAudio => audio != null;

  String badgeKey(String languageCode) {
    if (hasVideo && hasAudio) return 'both';
    if (hasVideo) return 'video';
    if (hasAudio) return 'audio';
    return 'none';
  }

  MediaTrack? trackFor(MediaKind kind) =>
      kind == MediaKind.video ? (video ?? audio) : (audio ?? video);

  bool supports(MediaKind kind) => kind == MediaKind.video ? hasVideo : hasAudio;

  MediaKind get defaultKind => hasVideo ? MediaKind.video : MediaKind.audio;

  factory Sermon.fromJson(Map<String, dynamic> json) {
    final videoType = (json['videoType'] ?? json['video_type'] ?? 'youtube').toString();
    final ytId = (json['youtubeVideoId'] ?? json['youtube_video_id'] ?? '').toString();
    final ytUrl = (json['youtubeVideoUrl'] ?? json['youtube_video_url'] ?? '').toString();

    MediaTrack? videoTrack = json['video'] == null
        ? null
        : MediaTrack.fromJson(json['video'] as Map<String, dynamic>);

    // Ensure top-level YouTube fields propagate into `videoTrack` if present
    if (videoTrack != null &&
        !videoTrack.hasYoutubeStream &&
        (ytId.isNotEmpty || ytUrl.isNotEmpty)) {
      videoTrack = MediaTrack(
        url: videoTrack.url,
        durationSeconds: videoTrack.durationSeconds,
        sizeBytes: videoTrack.sizeBytes,
        videoType: videoType,
        youtubeVideoId: ytId,
        youtubeVideoUrl: ytUrl,
        mimeType: videoTrack.mimeType,
        height: videoTrack.height,
        bitrateKbps: videoTrack.bitrateKbps,
      );
    }

    return Sermon(
      id: json['id'].toString(),
      seriesId: (json['seriesId'] ?? '1').toString(),
      categoryIds: (json['categoryIds'] as List?)
          ?.map((e) => e.toString())
          .toList(growable: false) ??
          const [],
      videoType: videoType,
      youtubeVideoId: ytId,
      youtubeVideoUrl: ytUrl,
      title: L10nText.fromJson(json['title'] as Map<String, dynamic>?),
      description: L10nText.fromJson(json['description'] as Map<String, dynamic>?),
      speaker: L10nText.fromJson(json['speaker'] as Map<String, dynamic>?),
      thumbnail: L10nAsset.fromJson(json['thumbnail'] as Map<String, dynamic>?),
      tags: L10nList.fromJson(json['tags'] as Map<String, dynamic>?),
      publishedAt: DateTime.tryParse((json['publishedAt'] ?? '').toString())?.toLocal() ??
          DateTime.now().subtract(const Duration(days: 30)),
      durationSeconds: (json['durationSeconds'] as num?)?.round() ?? 0,
      audio: json['audio'] == null
          ? null
          : MediaTrack.fromJson(json['audio'] as Map<String, dynamic>),
      video: videoTrack,
      stats: SermonStats.fromJson((json['stats'] ?? const {}) as Map<String, dynamic>),
      flags: SermonFlags.fromJson(json['flags'] as Map<String, dynamic>?),
    );
  }
}

class Series {
  const Series({
    required this.id,
    required this.name,
    required this.description,
    required this.accentHex,
  });

  final String id;
  final L10nText name;
  final L10nText description;
  final String accentHex;

  factory Series.fromJson(Map<String, dynamic> json) => Series(
    id: json['id'].toString(),
    name: L10nText.fromJson(json['name'] as Map<String, dynamic>?),
    description: L10nText.fromJson(json['description'] as Map<String, dynamic>?),
    accentHex: (json['accent'] ?? '#E0A93F').toString(),
  );
}

class SermonCategory {
  const SermonCategory({required this.id, required this.name, required this.icon});

  final String id;
  final L10nText name;
  final String icon;

  factory SermonCategory.fromJson(Map<String, dynamic> json) => SermonCategory(
    id: json['id'].toString(),
    name: L10nText.fromJson(json['name'] as Map<String, dynamic>?),
    icon: (json['icon'] ?? 'faith').toString(),
  );
}

class SpeakerInfo {
  const SpeakerInfo({required this.id, required this.name, required this.title});

  final String id;
  final L10nText name;
  final L10nText title;

  factory SpeakerInfo.fromJson(Map<String, dynamic> json) => SpeakerInfo(
    id: (json['id'] ?? 'spk').toString(),
    name: L10nText.fromJson(json['name'] as Map<String, dynamic>?),
    title: L10nText.fromJson(json['title'] as Map<String, dynamic>?),
  );
}

class HomeSection {
  const HomeSection({
    required this.id,
    required this.title,
    this.subtitle,
    required this.itemIds,
    this.style = 'rail',
    this.accentHex = '#E0A93F',
  });

  final String id;
  final L10nText title;
  final L10nText? subtitle;
  final List<String> itemIds;
  final String style;
  final String accentHex;

  factory HomeSection.fromJson(Map<String, dynamic> json) {
    return HomeSection(
      id: (json['id'] ?? 'sec_custom').toString(),
      title: L10nText.fromJson(json['title'] as Map<String, dynamic>?),
      subtitle: json['subtitle'] is Map<String, dynamic>
          ? L10nText.fromJson(json['subtitle'] as Map<String, dynamic>)
          : null,
      itemIds: (json['itemIds'] as List?)?.map((e) => e.toString()).toList(growable: false) ??
          const [],
      style: (json['style'] ?? 'rail').toString(),
      accentHex: (json['accent'] ?? '#E0A93F').toString(),
    );
  }
}

class LevelPlayConfig {
  const LevelPlayConfig({
    this.androidAppKey = defaultAppKey,
    this.iosAppKey = defaultAppKey,
    this.mediatedNetworks = const ['admob', 'meta', 'unity_ads'],
    this.bannerAdUnitId = defaultBannerAdUnitId,
    this.interstitialAdUnitId = defaultInterstitialAdUnitId,
    this.rewardedAdUnitId = defaultRewardedAdUnitId,
    this.nativeAdUnitId = defaultNativeAdUnitId,
  });

  static const String defaultAppKey = '297b2dc65';
  static const String defaultBannerAdUnitId = 'eixtfx7xtn849kxk';
  static const String defaultInterstitialAdUnitId = 'u25bldfdc3ywthss';
  static const String defaultRewardedAdUnitId = '136f65fisvibku68';
  static const String defaultNativeAdUnitId = 'rz3nxh6h5uwovosl';

  final String androidAppKey;
  final String iosAppKey;
  final List<String> mediatedNetworks;
  final String bannerAdUnitId;
  final String interstitialAdUnitId;
  final String rewardedAdUnitId;
  final String nativeAdUnitId;

  static String _cleanOrFallback(
      dynamic raw,
      String fallback, {
        Set<String> legacyPlaceholders = const {},
      }) {
    final val = (raw ?? '').toString().trim();
    if (val.isEmpty || legacyPlaceholders.contains(val) || val.startsWith('lp_')) {
      return fallback;
    }
    return val;
  }

  factory LevelPlayConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const LevelPlayConfig();
    return LevelPlayConfig(
      androidAppKey: _cleanOrFallback(
        json['androidAppKey'],
        defaultAppKey,
        legacyPlaceholders: const {'1d95b7dd5'},
      ),
      iosAppKey: _cleanOrFallback(
        json['iosAppKey'],
        defaultAppKey,
        legacyPlaceholders: const {'1d95b7dd5'},
      ),
      mediatedNetworks: (json['mediatedNetworks'] as List?)
          ?.map((e) => e.toString())
          .toList(growable: false) ??
          const ['admob', 'meta', 'unity_ads'],
      bannerAdUnitId: _cleanOrFallback(json['bannerAdUnitId'], defaultBannerAdUnitId),
      interstitialAdUnitId: _cleanOrFallback(
        json['interstitialAdUnitId'],
        defaultInterstitialAdUnitId,
      ),
      rewardedAdUnitId: _cleanOrFallback(json['rewardedAdUnitId'], defaultRewardedAdUnitId),
      nativeAdUnitId: _cleanOrFallback(json['nativeAdUnitId'], defaultNativeAdUnitId),
    );
  }
}

class AdMobConfig {
  const AdMobConfig({
    this.androidAppOpenUnitId = 'ca-app-pub-3940256099942544/9257395921',
    this.iosAppOpenUnitId = 'ca-app-pub-3940256099942544/5575463023',
  });

  final String androidAppOpenUnitId;
  final String iosAppOpenUnitId;

  factory AdMobConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AdMobConfig();
    return AdMobConfig(
      androidAppOpenUnitId:
      (json['androidAppOpenUnitId'] ?? 'ca-app-pub-3940256099942544/9257395921').toString(),
      iosAppOpenUnitId:
      (json['iosAppOpenUnitId'] ?? 'ca-app-pub-3940256099942544/5575463023').toString(),
    );
  }
}

class AdConfig {
  const AdConfig({
    this.enabled = true,
    this.onlyInEnglish = false,
    this.allowedLanguages = const ['am', 'en'],
    this.bannerEnabled = true,
    this.interstitialEnabled = true,
    this.interstitialClickThreshold = 3,
    this.rewardedDownloadsEnabled = true,
    this.nativeAdsEnabled = true,
    this.nativeAdInterval = 4,
    this.appOpenAdEnabled = true,
    this.appOpenCooldownMinutes = 30,
    this.levelPlay = const LevelPlayConfig(),
    this.admob = const AdMobConfig(),
  });

  final bool enabled;
  final bool onlyInEnglish;
  final List<String> allowedLanguages;
  final bool bannerEnabled;
  final bool interstitialEnabled;
  final int interstitialClickThreshold;
  final bool rewardedDownloadsEnabled;
  final bool nativeAdsEnabled;
  final int nativeAdInterval;
  final bool appOpenAdEnabled;
  final int appOpenCooldownMinutes;
  final LevelPlayConfig levelPlay;
  final AdMobConfig admob;

  bool isEligibleForLanguage(String languageCode) {
    if (!enabled) return false;
    if (onlyInEnglish && languageCode != 'en') return false;
    if (allowedLanguages.isNotEmpty && !allowedLanguages.contains(languageCode)) return false;
    return true;
  }

  AdConfig copyWith({bool? onlyInEnglish, bool? enabled}) {
    return AdConfig(
      enabled: enabled ?? this.enabled,
      onlyInEnglish: onlyInEnglish ?? this.onlyInEnglish,
      allowedLanguages: allowedLanguages,
      bannerEnabled: bannerEnabled,
      interstitialEnabled: interstitialEnabled,
      interstitialClickThreshold: interstitialClickThreshold,
      rewardedDownloadsEnabled: rewardedDownloadsEnabled,
      nativeAdsEnabled: nativeAdsEnabled,
      nativeAdInterval: nativeAdInterval,
      appOpenAdEnabled: appOpenAdEnabled,
      appOpenCooldownMinutes: appOpenCooldownMinutes,
      levelPlay: levelPlay,
      admob: admob,
    );
  }

  factory AdConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AdConfig();
    return AdConfig(
      enabled: json['enabled'] != false,
      onlyInEnglish: json['onlyInEnglish'] == true,
      allowedLanguages: (json['allowedLanguages'] as List?)
          ?.map((e) => e.toString())
          .toList(growable: false) ??
          const ['am', 'en'],
      bannerEnabled: json['bannerEnabled'] != false,
      interstitialEnabled: json['interstitialEnabled'] != false,
      interstitialClickThreshold:
      ((json['interstitialClickThreshold'] as num?)?.round() ?? 3).clamp(1, 20),
      rewardedDownloadsEnabled: json['rewardedDownloadsEnabled'] != false,
      nativeAdsEnabled: json['nativeAdsEnabled'] != false,
      nativeAdInterval: ((json['nativeAdInterval'] as num?)?.round() ?? 4).clamp(2, 20),
      appOpenAdEnabled: json['appOpenAdEnabled'] != false,
      appOpenCooldownMinutes:
      ((json['appOpenCooldownMinutes'] as num?)?.round() ?? 30).clamp(1, 240),
      levelPlay: LevelPlayConfig.fromJson(json['levelPlay'] as Map<String, dynamic>?),
      admob: AdMobConfig.fromJson(json['admob'] as Map<String, dynamic>?),
    );
  }
}

class NotificationTopic {
  const NotificationTopic({
    required this.id,
    required this.name,
    required this.description,
    this.defaultEnabled = true,
  });

  final String id;
  final L10nText name;
  final L10nText description;
  final bool defaultEnabled;

  factory NotificationTopic.fromJson(Map<String, dynamic> json) {
    return NotificationTopic(
      id: (json['id'] ?? 'general').toString(),
      name: L10nText.fromJson(json['name'] as Map<String, dynamic>?),
      description: L10nText.fromJson(json['description'] as Map<String, dynamic>?),
      defaultEnabled: json['defaultEnabled'] != false,
    );
  }
}

class NotificationConfig {
  const NotificationConfig({
    this.oneSignalAppId = '',
    this.firebaseEnabled = true,
    this.oneSignalEnabled = true,
    this.defaultSubscribed = true,
    this.topics = const [],
  });

  final String oneSignalAppId;
  final bool firebaseEnabled;
  final bool oneSignalEnabled;
  final bool defaultSubscribed;
  final List<NotificationTopic> topics;

  factory NotificationConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const NotificationConfig();
    return NotificationConfig(
      oneSignalAppId: (json['oneSignalAppId'] ?? '').toString(),
      firebaseEnabled: json['firebaseEnabled'] != false,
      oneSignalEnabled: json['oneSignalEnabled'] != false,
      defaultSubscribed: json['defaultSubscribed'] != false,
      topics: (json['topics'] as List?)
          ?.map((e) => NotificationTopic.fromJson(e as Map<String, dynamic>))
          .toList(growable: false) ??
          const [],
    );
  }
}

class SibketsPayload {
  const SibketsPayload({
    required this.version,
    required this.generatedAt,
    required this.speaker,
    required this.sermons,
    required this.series,
    required this.categories,
    this.homeSections = const [],
    this.adConfig = const AdConfig(),
    this.notificationConfig = const NotificationConfig(),
  });

  final String version;
  final String generatedAt;
  final SpeakerInfo speaker;
  final List<Sermon> sermons;
  final List<Series> series;
  final List<SermonCategory> categories;
  final List<HomeSection> homeSections;
  final AdConfig adConfig;
  final NotificationConfig notificationConfig;

  factory SibketsPayload.fromJson(Map<String, dynamic> json) {
    final meta = (json['meta'] ?? const {}) as Map<String, dynamic>;
    return SibketsPayload(
      version: (meta['version'] ?? '2.0.0').toString(),
      generatedAt: (meta['generatedAt'] ?? '').toString(),
      speaker: SpeakerInfo.fromJson((meta['speaker'] ?? const {}) as Map<String, dynamic>),
      sermons: (json['sermons'] as List? ?? const [])
          .map((e) => Sermon.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      series: (json['series'] as List? ?? const [])
          .map((e) => Series.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      categories: (json['categories'] as List? ?? const [])
          .map((e) => SermonCategory.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      homeSections: (json['homeSections'] as List? ?? const [])
          .map((e) => HomeSection.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      adConfig: AdConfig.fromJson(json['ads'] as Map<String, dynamic>?),
      notificationConfig:
      NotificationConfig.fromJson(json['notifications'] as Map<String, dynamic>?),
    );
  }
}

class PlaybackProgress {
  const PlaybackProgress({
    required this.sermonId,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.kind,
    required this.updatedAt,
    this.completed = false,
  });

  final String sermonId;
  final int positionSeconds;
  final int durationSeconds;
  final MediaKind kind;
  final DateTime updatedAt;
  final bool completed;

  double get fraction =>
      durationSeconds <= 0 ? 0 : (positionSeconds / durationSeconds).clamp(0.0, 1.0);

  bool get isFinished => completed || fraction >= 0.92;

  bool get isMeaningful => positionSeconds >= 5 && !isFinished;

  PlaybackProgress copyWith({
    int? positionSeconds,
    int? durationSeconds,
    MediaKind? kind,
    DateTime? updatedAt,
    bool? completed,
  }) {
    return PlaybackProgress(
      sermonId: sermonId,
      positionSeconds: positionSeconds ?? this.positionSeconds,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      kind: kind ?? this.kind,
      updatedAt: updatedAt ?? this.updatedAt,
      completed: completed ?? this.completed,
    );
  }

  factory PlaybackProgress.fromJson(Map<String, dynamic> json) => PlaybackProgress(
    sermonId: json['sermonId'].toString(),
    positionSeconds: (json['positionSeconds'] as num?)?.round() ?? 0,
    durationSeconds: (json['durationSeconds'] as num?)?.round() ?? 0,
    kind: (json['kind'] == 'video') ? MediaKind.video : MediaKind.audio,
    updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ?? DateTime.now(),
    completed: json['completed'] == true,
  );

  Map<String, dynamic> toJson() => {
    'sermonId': sermonId,
    'positionSeconds': positionSeconds,
    'durationSeconds': durationSeconds,
    'kind': kind.name,
    'updatedAt': updatedAt.toIso8601String(),
    'completed': completed,
  };
}

class DownloadRecord {
  const DownloadRecord({
    required this.sermonId,
    required this.kind,
    required this.localPath,
    required this.bytes,
    required this.completedAt,
  });

  final String sermonId;
  final MediaKind kind;
  final String localPath;
  final int bytes;
  final DateTime completedAt;

  String get key => '${sermonId}_${kind.name}';

  factory DownloadRecord.fromJson(Map<String, dynamic> json) => DownloadRecord(
    sermonId: json['sermonId'].toString(),
    kind: (json['kind'] == 'video') ? MediaKind.video : MediaKind.audio,
    localPath: (json['localPath'] ?? '').toString(),
    bytes: (json['bytes'] as num?)?.round() ?? 0,
    completedAt: DateTime.tryParse((json['completedAt'] ?? '').toString()) ?? DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'sermonId': sermonId,
    'kind': kind.name,
    'localPath': localPath,
    'bytes': bytes,
    'completedAt': completedAt.toIso8601String(),
  };
}
