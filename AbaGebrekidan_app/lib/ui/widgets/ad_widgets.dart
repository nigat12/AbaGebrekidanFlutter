import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:unity_levelplay_mediation/unity_levelplay_mediation.dart';

import '../../services/ad_logger.dart';
import '../../services/ad_service.dart';
import '../../theme/app_theme.dart';

/// Real Banner Ad mediated via Unity LevelPlay (`LevelPlayBannerAdView`).
/// Uses `ClipRect` + `AnimatedAlign(heightFactor: 0.0)` while loading so the
/// native platform view has valid finite dimensions (320x50) without taking
/// any layout space until `onAdLoaded` fires.
class LevelPlayBannerBar extends StatefulWidget {
  const LevelPlayBannerBar({super.key});

  @override
  State<LevelPlayBannerBar> createState() => _LevelPlayBannerBarState();
}

class _LevelPlayBannerBarState extends State<LevelPlayBannerBar>
    with LevelPlayBannerAdViewListener {
  GlobalKey<LevelPlayBannerAdViewState> _bannerKey =
  GlobalKey<LevelPlayBannerAdViewState>();
  final LevelPlayAdSize _adSize = LevelPlayAdSize.BANNER;

  bool _isLoaded = false;
  String? _mountedAdUnitId;

  void _recreateBannerIfUnitChanged(String adUnitId) {
    if (_mountedAdUnitId == adUnitId) return;
    if (_mountedAdUnitId != null) {
      AdLogger.info(
        'Banner',
        'Banner adUnitId changed ($_mountedAdUnitId -> $adUnitId) — recreating view',
      );
      _bannerKey.currentState?.destroy();
      _bannerKey = GlobalKey<LevelPlayBannerAdViewState>();
      _isLoaded = false;
    }
    _mountedAdUnitId = adUnitId;
  }

  @override
  void dispose() {
    AdLogger.info('Banner', 'Disposing LevelPlayBannerBar and destroying native banner');
    _bannerKey.currentState?.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adService = context.watch<AdService>();
    if (!adService.showBanner) {
      return const SizedBox.shrink();
    }

    final adUnitId = adService.config.levelPlay.bannerAdUnitId.trim();
    if (adUnitId.isEmpty) {
      return const SizedBox.shrink();
    }
    _recreateBannerIfUnitChanged(adUnitId);

    final bannerHeight = _adSize.height.toDouble();
    final bannerWidth = _adSize.width.toDouble();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ClipRect(
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.center,
        heightFactor: _isLoaded ? 1.0 : 0.0,
        child: Opacity(
          opacity: _isLoaded ? 1.0 : 0.0,
          child: IgnorePointer(
            ignoring: !_isLoaded,
            child: ColoredBox(
              color: isDark ? const Color(0xFF101726) : const Color(0xFFF6F1E4),
              child: SizedBox(
                width: double.infinity,
                height: bannerHeight + 8,
                child: Center(
                  child: SizedBox(
                    width: bannerWidth,
                    height: bannerHeight,
                    child: LevelPlayBannerAdView(
                      key: _bannerKey,
                      adUnitId: adUnitId,
                      adSize: _adSize,
                      listener: this,
                      impressionDataListener: adService.impressionListener,
                      onPlatformViewCreated: () {
                        AdLogger.info(
                          'Banner',
                          'onPlatformViewCreated — calling loadAd()',
                          'unitId=$adUnitId, size=${_adSize.width}x${_adSize.height}',
                        );
                        _bannerKey.currentState?.loadAd();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------- LevelPlayBannerAdViewListener Callbacks ------

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) {
    AdLogger.info('Banner', 'onAdLoaded', adInfo);
    if (mounted && !_isLoaded) {
      setState(() => _isLoaded = true);
    }
  }

  @override
  void onAdLoadFailed(LevelPlayAdError error) {
    AdLogger.error(
      'Banner',
      'onAdLoadFailed',
      'code=${error.errorCode}, message=${error.errorMessage}, unitId=${error.adUnitId}',
    );
    if (mounted && _isLoaded) {
      setState(() => _isLoaded = false);
    }
  }

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {
    AdLogger.info('Banner', 'onAdDisplayed', adInfo);
  }

  @override
  void onAdDisplayFailed(LevelPlayAdInfo adInfo, LevelPlayAdError error) {
    AdLogger.error('Banner', 'onAdDisplayFailed', '$error | $adInfo');
  }

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {
    AdLogger.info('Banner', 'onAdClicked', adInfo);
  }

  @override
  void onAdExpanded(LevelPlayAdInfo adInfo) {
    AdLogger.info('Banner', 'onAdExpanded', adInfo);
  }

  @override
  void onAdCollapsed(LevelPlayAdInfo adInfo) {
    AdLogger.info('Banner', 'onAdCollapsed', adInfo);
  }

  @override
  void onAdLeftApplication(LevelPlayAdInfo adInfo) {
    AdLogger.info('Banner', 'onAdLeftApplication', adInfo);
  }
}

/// Real Native Ad Row for SliverLists / ListViews (Explore, Detail, Collection,
/// Player, Search).
/// Avoids `Container.clipBehavior` completely — uses `ClipRect` + `ClipRRect` +
/// `DecoratedBox` so Flutter's Container decoration assertion can never trigger.
class NativeAdSermonRow extends StatefulWidget {
  const NativeAdSermonRow({super.key, required this.slotIndex});

  final int slotIndex;

  @override
  State<NativeAdSermonRow> createState() => _NativeAdSermonRowState();
}

class _NativeAdSermonRowState extends State<NativeAdSermonRow>
    with LevelPlayNativeAdListener {
  static const double _templateHeight = 152.0;

  LevelPlayNativeAd? _nativeAd;
  bool _initializedAdObject = false;
  bool _isLoaded = false;
  bool _hasFailed = false;

  void _ensureNativeAdCreated() {
    if (_initializedAdObject) return;
    _initializedAdObject = true;

    try {
      AdLogger.info(
        'NativeAd',
        'Building LevelPlayNativeAd for slot=${widget.slotIndex}',
      );
      _nativeAd = LevelPlayNativeAd.builder().withListener(this).build();
    } catch (e, st) {
      _hasFailed = true;
      AdLogger.error(
        'NativeAd',
        'Exception building LevelPlayNativeAd for slot=${widget.slotIndex}',
        e,
        st,
      );
    }
  }

  @override
  void dispose() {
    if (_nativeAd != null) {
      AdLogger.info(
        'NativeAd',
        'Destroying LevelPlayNativeAd for slot=${widget.slotIndex}',
      );
      _nativeAd?.destroyAd();
      _nativeAd = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adService = context.watch<AdService>();
    if (!adService.showNativeAds || _hasFailed) {
      return const SizedBox.shrink();
    }

    _ensureNativeAdCreated();
    if (_nativeAd == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF161E2E) : const Color(0xFFFAF5E8);
    final titleColor = isDark ? Colors.white : const Color(0xFF1C1915);
    final bodyColor = isDark ? const Color(0xFFB5BDCC) : const Color(0xFF5D564C);
    final radius = BorderRadius.circular(Radii.md + 4);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final adViewWidth = (screenWidth - 40).clamp(260.0, 900.0);

    return ClipRect(
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        heightFactor: _isLoaded ? 1.0 : 0.0,
        child: Opacity(
          opacity: _isLoaded ? 1.0 : 0.0,
          child: IgnorePointer(
            ignoring: !_isLoaded,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: radius,
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: isDark ? 0.38 : 0.50),
                    width: 1.0,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.md + 2),
                    child: SizedBox(
                      width: adViewWidth,
                      height: _templateHeight,
                      child: LevelPlayNativeAdView(
                        width: adViewWidth,
                        height: _templateHeight,
                        nativeAd: _nativeAd,
                        templateType: LevelPlayTemplateType.SMALL,
                        templateStyle: LevelPlayNativeAdTemplateStyle(
                          mainBackgroundColor: bgColor,
                          titleStyle: LevelPlayNativeAdElementStyle(
                            textSize: 14,
                            textColor: titleColor,
                            fontStyle: LevelPlayNativeTemplateFontStyle.bold,
                          ),
                          advertiserStyle: LevelPlayNativeAdElementStyle(
                            textSize: 11,
                            textColor: AppColors.gold,
                            fontStyle: LevelPlayNativeTemplateFontStyle.bold,
                          ),
                          bodyStyle: LevelPlayNativeAdElementStyle(
                            textSize: 12,
                            textColor: bodyColor,
                            fontStyle: LevelPlayNativeTemplateFontStyle.normal,
                          ),
                          callToActionStyle: LevelPlayNativeAdElementStyle(
                            backgroundColor: AppColors.gold,
                            textColor: const Color(0xFF22170A),
                            textSize: 12,
                            fontStyle: LevelPlayNativeTemplateFontStyle.bold,
                            cornerRadius: 8,
                          ),
                        ),
                        onPlatformViewCreated: () {
                          AdLogger.info(
                            'NativeAd',
                            'onPlatformViewCreated (slot=${widget.slotIndex}) — calling loadAd()',
                          );
                          _nativeAd?.loadAd();
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------ LevelPlayNativeAdListener Callbacks --------

  @override
  void onAdLoaded(LevelPlayNativeAd nativeAd, AdInfo adInfo) {
    AdLogger.info(
      'NativeAd',
      'onAdLoaded (slot=${widget.slotIndex})',
      'title="${nativeAd.title}", advertiser="${nativeAd.advertiser}" | $adInfo',
    );
    if (mounted && !_isLoaded) {
      setState(() => _isLoaded = true);
    }
  }

  @override
  void onAdLoadFailed(LevelPlayNativeAd nativeAd, IronSourceError error) {
    AdLogger.error(
      'NativeAd',
      'onAdLoadFailed (slot=${widget.slotIndex})',
      'code=${error.errorCode}, message=${error.message}',
    );
    if (mounted) {
      setState(() {
        _isLoaded = false;
        _hasFailed = true;
      });
    }
  }

  @override
  void onAdImpression(LevelPlayNativeAd nativeAd, AdInfo adInfo) {
    AdLogger.info('NativeAd', 'onAdImpression (slot=${widget.slotIndex})', adInfo);
  }

  @override
  void onAdClicked(LevelPlayNativeAd nativeAd, AdInfo adInfo) {
    AdLogger.info('NativeAd', 'onAdClicked (slot=${widget.slotIndex})', adInfo);
  }
}
