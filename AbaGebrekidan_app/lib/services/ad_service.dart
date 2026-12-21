import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:unity_levelplay_mediation/unity_levelplay_mediation.dart';

import '../models/sermon.dart';
import 'ad_logger.dart';

/// Pure Unity LevelPlay Mediation Service (`unity_levelplay_mediation`):
/// - Mediates AdMob, Meta Audience Network, and Unity Ads via LevelPlay adapters
///   without needing `google_mobile_ads` (preventing duplicate GMS/Next-Gen SDK classes).
/// - Zero mock/sample placeholder ads: only real mediated ads are ever displayed.
/// - Every event is logged with the `ADRELATED` tag.
class AdService extends ChangeNotifier
    implements LevelPlayInitListener, LevelPlayImpressionDataListener {
  AdService();

  AdConfig _config = const AdConfig();
  String _activeLanguageCode = 'am';

  bool _initializing = false;
  bool _levelPlayReady = false;
  bool _bannerDismissedForSession = false;

  int _sermonClickCounter = 0;

  // Fullscreen & foreground cooldown tracking
  bool _isShowingFullScreenAd = false;
  DateTime? _lastFullScreenClosedAt;
  DateTime? _lastForegroundAdShownAt;
  AppLifecycleListener? _lifecycleListener;

  // LevelPlay Interstitial state
  LevelPlayInterstitialAd? _interstitialAd;
  String? _boundInterstitialUnitId;
  bool _isLoadingInterstitial = false;
  int _interstitialRetryAttempt = 0;
  Timer? _interstitialRetryTimer;
  Completer<void>? _interstitialCloseCompleter;

  // LevelPlay Rewarded state
  LevelPlayRewardedAd? _rewardedAd;
  String? _boundRewardedUnitId;
  bool _isLoadingRewarded = false;
  int _rewardedRetryAttempt = 0;
  Timer? _rewardedRetryTimer;
  Completer<bool>? _rewardedSessionCompleter;
  bool _rewardEarnedInCurrentSession = false;

  // LevelPlay Init Retry
  int _initRetryAttempt = 0;
  Timer? _initRetryTimer;

  AdConfig get config => _config;
  bool get isLevelPlayReady => _levelPlayReady;
  int get sermonClickCounter => _sermonClickCounter;

  bool get isSupportedMobilePlatform =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);

  /// True when ads are enabled on a mobile platform and the active language is eligible.
  bool get shouldShowAds =>
      isSupportedMobilePlatform && _config.isEligibleForLanguage(_activeLanguageCode);

  /// Only true once LevelPlay has succeeded `onInitSuccess`.
  bool get showBanner =>
      shouldShowAds &&
          _levelPlayReady &&
          _config.bannerEnabled &&
          !_bannerDismissedForSession &&
          _config.levelPlay.bannerAdUnitId.isNotEmpty;

  /// Only true once LevelPlay has succeeded `onInitSuccess`.
  bool get showNativeAds =>
      shouldShowAds &&
          _levelPlayReady &&
          _config.nativeAdsEnabled &&
          _config.levelPlay.nativeAdUnitId.isNotEmpty;

  int get nativeAdInterval => _config.nativeAdInterval.clamp(2, 20);

  bool get requireRewardForDownload =>
      shouldShowAds &&
          _levelPlayReady &&
          _config.rewardedDownloadsEnabled &&
          _config.levelPlay.rewardedAdUnitId.isNotEmpty;

  LevelPlayImpressionDataListener get impressionListener => this;

  // --------------------------------------------------- Configuration & Init ----

  Future<void> configure({
    required AdConfig config,
    required String languageCode,
  }) async {
    _config = config;
    _activeLanguageCode = languageCode;
    AdLogger.info(
      'AdService',
      'configure called (LevelPlay-only mode)',
      'lang=$languageCode, enabled=${config.enabled}, shouldShowAds=$shouldShowAds, '
          'onlyInEnglish=${config.onlyInEnglish}, '
          'appKey=${_resolvedLevelPlayAppKey}, '
          'banner=${config.levelPlay.bannerAdUnitId}, '
          'interstitial=${config.levelPlay.interstitialAdUnitId}, '
          'rewarded=${config.levelPlay.rewardedAdUnitId}, '
          'native=${config.levelPlay.nativeAdUnitId}',
    );
    notifyListeners();

    if (!isSupportedMobilePlatform) {
      AdLogger.warn(
        'AdService',
        'Platform is Web or Desktop — skipping native LevelPlay SDK initialization',
      );
      return;
    }

    if (config.enabled) {
      await _initializeLevelPlayIfNeeded();
    }
  }

  void updateLanguage(String languageCode) {
    if (_activeLanguageCode == languageCode) return;
    _activeLanguageCode = languageCode;
    AdLogger.info(
      'AdService',
      'Active language updated to $languageCode',
      'shouldShowAds=$shouldShowAds',
    );
    notifyListeners();
  }

  void updateConfig(AdConfig newConfig) {
    final prevLp = _config.levelPlay;
    _config = newConfig;
    AdLogger.info(
      'AdService',
      'AdConfig updated',
      'enabled=${newConfig.enabled}, onlyInEnglish=${newConfig.onlyInEnglish}, shouldShowAds=$shouldShowAds',
    );

    if (_levelPlayReady) {
      if (prevLp.interstitialAdUnitId != newConfig.levelPlay.interstitialAdUnitId ||
          _interstitialAd == null) {
        _setupAndLoadInterstitial();
      }
      if (prevLp.rewardedAdUnitId != newConfig.levelPlay.rewardedAdUnitId ||
          _rewardedAd == null) {
        _setupAndLoadRewarded();
      }
    } else if (newConfig.enabled && !_initializing && isSupportedMobilePlatform) {
      unawaited(_initializeLevelPlayIfNeeded());
    }

    notifyListeners();
  }

  void dismissBannerForSession() {
    _bannerDismissedForSession = true;
    AdLogger.info('Banner', 'User dismissed banner for current session');
    notifyListeners();
  }

  String get _resolvedLevelPlayAppKey => defaultTargetPlatform == TargetPlatform.iOS
      ? _config.levelPlay.iosAppKey.trim()
      : _config.levelPlay.androidAppKey.trim();

  Future<void> _initializeLevelPlayIfNeeded() async {
    if (_initializing || _levelPlayReady) return;
    _initializing = true;

    try {
      _lifecycleListener ??= AppLifecycleListener(
        onStateChange: (state) {
          if (state == AppLifecycleState.resumed) {
            AdLogger.info('Lifecycle', 'App resumed to foreground');
            unawaited(_tryShowForegroundInterstitialIfEligible());
          }
        },
      );

      await _initLevelPlay();
    } catch (e, st) {
      AdLogger.error('AdService', 'Unexpected exception during LevelPlay init', e, st);
    } finally {
      _initializing = false;
    }
  }

  Future<void> _initLevelPlay() async {
    final appKey = _resolvedLevelPlayAppKey;
    if (appKey.isEmpty) {
      AdLogger.error('LevelPlayInit', 'Cannot init LevelPlay — appKey is empty');
      return;
    }

    try {
      await LevelPlayPrivacySettings.setGDPRConsent(true);
      await LevelPlayPrivacySettings.setCCPA(false);
      await LevelPlayPrivacySettings.setCOPPA(false);

      if (kDebugMode) {
        AdLogger.info(
          'LevelPlayInit',
          'Enabling LevelPlay adapter debug logs & running validateIntegration()',
        );
        await LevelPlay.setAdaptersDebug(true);
        unawaited(LevelPlay.validateIntegration());
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _requestIosAttIfNeeded();
      }

      AdLogger.info(
        'LevelPlayInit',
        'Calling LevelPlay.init',
        'appKey=$appKey, platform=${defaultTargetPlatform.name}, networks=${_config.levelPlay.mediatedNetworks.join(",")}',
      );

      final initRequest = LevelPlayInitRequest.builder(appKey).build();
      await LevelPlay.init(initRequest: initRequest, initListener: this);
    } on PlatformException catch (e, st) {
      AdLogger.error('LevelPlayInit', 'PlatformException during LevelPlay.init', e, st);
    } catch (e, st) {
      AdLogger.error('LevelPlayInit', 'Exception during LevelPlay.init', e, st);
    }
  }

  Future<void> _requestIosAttIfNeeded() async {
    try {
      final status = await ATTrackingManager.getTrackingAuthorizationStatus();
      AdLogger.info('ATT', 'Current iOS ATT status', status);
      if (status == ATTStatus.NotDetermined) {
        final next = await ATTrackingManager.requestTrackingAuthorization();
        AdLogger.info('ATT', 'User responded to iOS ATT prompt', next);
      }
    } catch (e) {
      AdLogger.warn('ATT', 'Could not check/request iOS ATT authorization', e);
    }
  }

  // ----------------------------------------- LevelPlayInitListener Callbacks ----

  @override
  void onInitSuccess(LevelPlayConfiguration configuration) {
    _levelPlayReady = true;
    _initRetryAttempt = 0;
    _initRetryTimer?.cancel();

    AdLogger.info(
      'LevelPlayInit',
      'onInitSuccess — LevelPlay Mediation is READY',
      configuration,
    );

    _setupAndLoadInterstitial();
    _setupAndLoadRewarded();
    notifyListeners();
  }

  @override
  void onInitFailed(LevelPlayInitError error) {
    _levelPlayReady = false;
    AdLogger.error(
      'LevelPlayInit',
      'onInitFailed — Ads cannot load yet',
      'code=${error.errorCode}, message=${error.errorMessage}',
    );
    notifyListeners();

    if (_initRetryAttempt < 4 && _config.enabled) {
      _initRetryAttempt++;
      final delaySeconds = 10 * _initRetryAttempt;
      AdLogger.info(
        'LevelPlayInit',
        'Scheduling LevelPlay.init retry #$_initRetryAttempt in ${delaySeconds}s',
      );
      _initRetryTimer?.cancel();
      _initRetryTimer = Timer(Duration(seconds: delaySeconds), () {
        if (!_levelPlayReady && _config.enabled) {
          unawaited(_initLevelPlay());
        }
      });
    }
  }

  // ------------------------------- LevelPlayImpressionDataListener Callbacks ----

  @override
  void onImpressionSuccess(LevelPlayImpressionData impressionData) {
    AdLogger.info('ImpressionRevenue', 'onImpressionSuccess', impressionData);
  }

  // -------------------------- Optional Foreground Resume Ad via LevelPlay ----

  Future<void> _tryShowForegroundInterstitialIfEligible() async {
    if (!shouldShowAds || !_config.appOpenAdEnabled || !_config.interstitialEnabled) {
      return;
    }
    if (!_levelPlayReady || _interstitialAd == null || _isShowingFullScreenAd) {
      return;
    }
    if (_lastFullScreenClosedAt != null &&
        DateTime.now().difference(_lastFullScreenClosedAt!).inSeconds < 10) {
      AdLogger.info(
        'ForegroundAd',
        'Skip foreground ad — fullscreen ad just closed (<10s ago)',
      );
      return;
    }

    final now = DateTime.now();
    if (_lastForegroundAdShownAt != null) {
      final elapsedMin = now.difference(_lastForegroundAdShownAt!).inMinutes;
      if (elapsedMin < _config.appOpenCooldownMinutes) {
        AdLogger.info(
          'ForegroundAd',
          'Skip foreground ad — cooldown active ($elapsedMin/${_config.appOpenCooldownMinutes} min)',
        );
        return;
      }
    } else {
      // Record initial session timestamp so it doesn't pop immediately on first launch
      _lastForegroundAdShownAt = now;
      return;
    }

    try {
      final ready = await _interstitialAd!.isAdReady();
      if (!ready) {
        AdLogger.info('ForegroundAd', 'Interstitial not ready on resume — reloading');
        _loadInterstitial();
        return;
      }
      _isShowingFullScreenAd = true;
      _lastForegroundAdShownAt = now;
      AdLogger.info('ForegroundAd', 'Showing LevelPlay interstitial on warm app resume');
      await _interstitialAd!.showAd();
    } catch (e, st) {
      _isShowingFullScreenAd = false;
      AdLogger.error('ForegroundAd', 'Failed showing foreground interstitial', e, st);
    }
  }

  // ---------------------------------------- LevelPlay Interstitial Management ----

  void _setupAndLoadInterstitial() {
    if (!_levelPlayReady || !_config.interstitialEnabled) return;
    final unitId = _config.levelPlay.interstitialAdUnitId.trim();
    if (unitId.isEmpty) {
      AdLogger.warn('Interstitial', 'interstitialAdUnitId is empty — skipping setup');
      return;
    }

    if (_interstitialAd == null || _boundInterstitialUnitId != unitId) {
      _interstitialAd?.dispose();
      _boundInterstitialUnitId = unitId;
      final ad = LevelPlayInterstitialAd(adUnitId: unitId);
      ad.setListener(_InterstitialListenerProxy(this));
      ad.setImpressionDataListener(this);
      _interstitialAd = ad;
      AdLogger.info('Interstitial', 'Created LevelPlayInterstitialAd instance', 'unitId=$unitId');
    }

    _loadInterstitial();
  }

  void _loadInterstitial() {
    final ad = _interstitialAd;
    if (ad == null || _isLoadingInterstitial || !_levelPlayReady) return;
    _isLoadingInterstitial = true;
    AdLogger.info('Interstitial', 'Calling loadAd()', 'unitId=$_boundInterstitialUnitId');
    ad.loadAd();
  }

  void _scheduleInterstitialRetry() {
    _interstitialRetryTimer?.cancel();
    _interstitialRetryAttempt = (_interstitialRetryAttempt + 1).clamp(1, 5);
    final delaySec = 5 * (1 << (_interstitialRetryAttempt - 1));
    AdLogger.info(
      'Interstitial',
      'Scheduling load retry #$_interstitialRetryAttempt in ${delaySec}s',
    );
    _interstitialRetryTimer = Timer(Duration(seconds: delaySec), () {
      if (_levelPlayReady && _config.interstitialEnabled) {
        _loadInterstitial();
      }
    });
  }

  /// Called whenever a user taps a sermon to open or play it.
  /// Shows a real Unity LevelPlay interstitial every `interstitialClickThreshold` clicks.
  Future<void> recordSermonInteraction(BuildContext context) async {
    if (!shouldShowAds || !_config.interstitialEnabled) {
      AdLogger.info(
        'Interstitial',
        'Interaction ignored (shouldShowAds=$shouldShowAds, interstitialEnabled=${_config.interstitialEnabled})',
      );
      return;
    }

    _sermonClickCounter++;
    final threshold = _config.interstitialClickThreshold.clamp(1, 20);
    AdLogger.info(
      'Interstitial',
      'Sermon interaction recorded',
      'click=$_sermonClickCounter, threshold=$threshold',
    );

    if (_sermonClickCounter % threshold != 0) return;

    if (!_levelPlayReady || _interstitialAd == null) {
      AdLogger.warn(
        'Interstitial',
        'Threshold reached, but LevelPlay is not ready yet — proceeding without ad',
      );
      return;
    }

    if (_isShowingFullScreenAd) {
      AdLogger.warn('Interstitial', 'Another fullscreen ad is already showing — skipping');
      return;
    }

    try {
      final isReady = await _interstitialAd!.isAdReady();
      AdLogger.info('Interstitial', 'Checked isAdReady()', 'isReady=$isReady');
      if (!isReady) {
        AdLogger.warn(
          'Interstitial',
          'Interstitial not ready at click $_sermonClickCounter — reloading in background and continuing immediately',
        );
        _loadInterstitial();
        return;
      }

      _isShowingFullScreenAd = true;
      final completer = Completer<void>();
      _interstitialCloseCompleter = completer;

      AdLogger.info('Interstitial', 'Calling showAd()');
      await _interstitialAd!.showAd();

      await completer.future.timeout(
        const Duration(seconds: 90),
        onTimeout: () {
          AdLogger.warn('Interstitial', 'Await close timed out after 90s — releasing navigation');
          _isShowingFullScreenAd = false;
        },
      );
    } catch (e, st) {
      _isShowingFullScreenAd = false;
      AdLogger.error('Interstitial', 'Exception while showing interstitial', e, st);
    }
  }

  // ------------------------------------------ LevelPlay Rewarded Management ----

  void _setupAndLoadRewarded() {
    if (!_levelPlayReady || !_config.rewardedDownloadsEnabled) return;
    final unitId = _config.levelPlay.rewardedAdUnitId.trim();
    if (unitId.isEmpty) {
      AdLogger.warn('Rewarded', 'rewardedAdUnitId is empty — skipping setup');
      return;
    }

    if (_rewardedAd == null || _boundRewardedUnitId != unitId) {
      _rewardedAd?.dispose();
      _boundRewardedUnitId = unitId;
      final ad = LevelPlayRewardedAd(adUnitId: unitId);
      ad.setListener(_RewardedListenerProxy(this));
      ad.setImpressionDataListener(this);
      _rewardedAd = ad;
      AdLogger.info('Rewarded', 'Created LevelPlayRewardedAd instance', 'unitId=$unitId');
    }

    _loadRewarded();
  }

  void _loadRewarded() {
    final ad = _rewardedAd;
    if (ad == null || _isLoadingRewarded || !_levelPlayReady) return;
    _isLoadingRewarded = true;
    AdLogger.info('Rewarded', 'Calling loadAd()', 'unitId=$_boundRewardedUnitId');
    ad.loadAd();
  }

  void _scheduleRewardedRetry() {
    _rewardedRetryTimer?.cancel();
    _rewardedRetryAttempt = (_rewardedRetryAttempt + 1).clamp(1, 5);
    final delaySec = 5 * (1 << (_rewardedRetryAttempt - 1));
    AdLogger.info(
      'Rewarded',
      'Scheduling load retry #$_rewardedRetryAttempt in ${delaySec}s',
    );
    _rewardedRetryTimer = Timer(Duration(seconds: delaySec), () {
      if (_levelPlayReady && _config.rewardedDownloadsEnabled) {
        _loadRewarded();
      }
    });
  }

  /// Gates sermon downloads behind a real Unity LevelPlay Rewarded Ad when ready.
  Future<bool> requestRewardedDownload(
      BuildContext context, {
        required Sermon sermon,
      }) async {
    if (!requireRewardForDownload) {
      AdLogger.info(
        'Rewarded',
        'Download unlocked without ad (requireRewardForDownload=false)',
        'sermonId=${sermon.id}',
      );
      return true;
    }

    final ad = _rewardedAd;
    if (ad == null) {
      AdLogger.warn(
        'Rewarded',
        'Rewarded instance is null — unlocking download without blocking user',
      );
      _setupAndLoadRewarded();
      return true;
    }

    bool ready = false;
    try {
      ready = await ad.isAdReady();
    } catch (e) {
      AdLogger.error('Rewarded', 'Error checking isAdReady()', e);
    }

    AdLogger.info(
      'Rewarded',
      'Download requested for sermon=${sermon.id}',
      'isAdReady=$ready',
    );

    if (!ready) {
      AdLogger.warn(
        'Rewarded',
        'No real rewarded ad available right now — reloading in background & allowing download',
      );
      _loadRewarded();
      return true;
    }

    if (!context.mounted) return false;

    final userAccepted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _RewardedDownloadPromptSheet(
        sermon: sermon,
        languageCode: _activeLanguageCode,
      ),
    );

    if (userAccepted != true) {
      AdLogger.info('Rewarded', 'User cancelled rewarded download prompt', 'sermon=${sermon.id}');
      return false;
    }

    return _showLoadedRewardedAd();
  }

  Future<bool> _showLoadedRewardedAd() async {
    final ad = _rewardedAd;
    if (ad == null) return true;

    final stillReady = await ad.isAdReady();
    if (!stillReady) {
      AdLogger.warn('Rewarded', 'Rewarded ad expired before showAd() — allowing download');
      _loadRewarded();
      return true;
    }

    _isShowingFullScreenAd = true;
    _rewardEarnedInCurrentSession = false;
    final completer = Completer<bool>();
    _rewardedSessionCompleter = completer;

    try {
      AdLogger.info('Rewarded', 'Calling showAd()');
      await ad.showAd();
      final earned = await completer.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () {
          AdLogger.warn(
            'Rewarded',
            'Rewarded session timed out — returning earned=$_rewardEarnedInCurrentSession',
          );
          _isShowingFullScreenAd = false;
          return _rewardEarnedInCurrentSession;
        },
      );
      AdLogger.info('Rewarded', 'Rewarded flow finished', 'earned=$earned');
      return earned;
    } catch (e, st) {
      _isShowingFullScreenAd = false;
      AdLogger.error('Rewarded', 'Exception calling showAd() — allowing download fallback', e, st);
      return true;
    }
  }

  @override
  void dispose() {
    _initRetryTimer?.cancel();
    _interstitialRetryTimer?.cancel();
    _rewardedRetryTimer?.cancel();
    _lifecycleListener?.dispose();
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
    super.dispose();
  }
}

// ============================================================================
// Listener Proxies for Interstitial & Rewarded
// ============================================================================

class _InterstitialListenerProxy with LevelPlayInterstitialAdListener {
  _InterstitialListenerProxy(this._service);

  final AdService _service;

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) {
    _service._isLoadingInterstitial = false;
    _service._interstitialRetryAttempt = 0;
    AdLogger.info('Interstitial', 'onAdLoaded', adInfo);
  }

  @override
  void onAdLoadFailed(LevelPlayAdError error) {
    _service._isLoadingInterstitial = false;
    AdLogger.error(
      'Interstitial',
      'onAdLoadFailed',
      'code=${error.errorCode}, message=${error.errorMessage}, unitId=${error.adUnitId}',
    );
    _service._scheduleInterstitialRetry();
  }

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {
    AdLogger.info('Interstitial', 'onAdDisplayed', adInfo);
  }

  @override
  void onAdDisplayFailed(LevelPlayAdError error, LevelPlayAdInfo adInfo) {
    AdLogger.error(
      'Interstitial',
      'onAdDisplayFailed',
      'error=${error.errorCode}:${error.errorMessage} | adInfo=$adInfo',
    );
    _service._isShowingFullScreenAd = false;
    _service._lastFullScreenClosedAt = DateTime.now();
    final c = _service._interstitialCloseCompleter;
    if (c != null && !c.isCompleted) c.complete();
    _service._interstitialCloseCompleter = null;
    _service._loadInterstitial();
  }

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {
    AdLogger.info('Interstitial', 'onAdClicked', adInfo);
  }

  @override
  void onAdClosed(LevelPlayAdInfo adInfo) {
    AdLogger.info('Interstitial', 'onAdClosed', adInfo);
    _service._isShowingFullScreenAd = false;
    _service._lastFullScreenClosedAt = DateTime.now();
    final c = _service._interstitialCloseCompleter;
    if (c != null && !c.isCompleted) c.complete();
    _service._interstitialCloseCompleter = null;
    _service._loadInterstitial();
  }

  @override
  void onAdInfoChanged(LevelPlayAdInfo adInfo) {
    AdLogger.info('Interstitial', 'onAdInfoChanged', adInfo);
  }
}

class _RewardedListenerProxy with LevelPlayRewardedAdListener {
  _RewardedListenerProxy(this._service);

  final AdService _service;

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) {
    _service._isLoadingRewarded = false;
    _service._rewardedRetryAttempt = 0;
    AdLogger.info('Rewarded', 'onAdLoaded', adInfo);
  }

  @override
  void onAdLoadFailed(LevelPlayAdError error) {
    _service._isLoadingRewarded = false;
    AdLogger.error(
      'Rewarded',
      'onAdLoadFailed',
      'code=${error.errorCode}, message=${error.errorMessage}, unitId=${error.adUnitId}',
    );
    _service._scheduleRewardedRetry();
  }

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {
    AdLogger.info('Rewarded', 'onAdDisplayed', adInfo);
  }

  @override
  void onAdDisplayFailed(LevelPlayAdError error, LevelPlayAdInfo adInfo) {
    AdLogger.error(
      'Rewarded',
      'onAdDisplayFailed',
      'error=${error.errorCode}:${error.errorMessage} | adInfo=$adInfo',
    );
    _service._isShowingFullScreenAd = false;
    _service._lastFullScreenClosedAt = DateTime.now();
    final c = _service._rewardedSessionCompleter;
    if (c != null && !c.isCompleted) c.complete(true);
    _service._rewardedSessionCompleter = null;
    _service._loadRewarded();
  }

  @override
  void onAdRewarded(LevelPlayReward reward, LevelPlayAdInfo adInfo) {
    _service._rewardEarnedInCurrentSession = true;
    AdLogger.info(
      'Rewarded',
      'onAdRewarded — User earned reward!',
      'reward=${reward.name}:${reward.amount} | adInfo=$adInfo',
    );
  }

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {
    AdLogger.info('Rewarded', 'onAdClicked', adInfo);
  }

  @override
  void onAdClosed(LevelPlayAdInfo adInfo) {
    AdLogger.info('Rewarded', 'onAdClosed', adInfo);
    _service._isShowingFullScreenAd = false;
    _service._lastFullScreenClosedAt = DateTime.now();

    Future<void>.delayed(const Duration(milliseconds: 350), () {
      final c = _service._rewardedSessionCompleter;
      if (c != null && !c.isCompleted) {
        c.complete(_service._rewardEarnedInCurrentSession);
      }
      _service._rewardedSessionCompleter = null;
      _service._loadRewarded();
    });
  }

  @override
  void onAdInfoChanged(LevelPlayAdInfo adInfo) {
    AdLogger.info('Rewarded', 'onAdInfoChanged', adInfo);
  }
}

class _RewardedDownloadPromptSheet extends StatelessWidget {
  const _RewardedDownloadPromptSheet({
    required this.sermon,
    required this.languageCode,
  });

  final Sermon sermon;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final isAm = languageCode == 'am';
    final theme = Theme.of(context);
    final title = isAm ? sermon.title.am : sermon.title.en;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: const Color(0xFFE0A93F).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.download_for_offline_rounded,
                color: Color(0xFFE0A93F),
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isAm ? 'ነፃ ማውረድን ይክፈቱ' : 'Unlock Offline Download',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              isAm
                  ? '«$title» ከመስመር ውጭ ለማዳመጥ አጭር የቪዲዮ ማስታወቂያ ይመልከቱ።'
                  : 'Watch a short video ad to unlock "$title" for offline playback.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(isAm ? 'ተው' : 'Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.play_circle_fill_rounded, size: 20),
                    label: Text(
                      isAm ? 'ማስታወቂያ እይና አውርድ' : 'Watch Ad & Download',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE0A93F),
                      foregroundColor: const Color(0xFF22170A),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
