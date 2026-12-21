import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../components.dart';
import '../format.dart';
import 'cover_image.dart';

/// Top-of-Home Hero Spotlight Carousel:
/// - On a fresh install (when `resumeSermon` is null), showcases the top
///   Featured / Latest sermons in a smooth swipeable carousel with auto-advance.
/// - When the user has an unfinished sermon (`resumeSermon != null`), places
///   that unfinished sermon as Slide 0 ("Continue Listening" + Resume button),
///   followed by Featured spotlight slides.
class HeroSpotlightCarousel extends StatefulWidget {
  const HeroSpotlightCarousel({
    super.key,
    required this.spotlightSermons,
    this.resumeSermon,
    required this.onPlaySermon,
    required this.onOpenDetail,
  });

  final List<Sermon> spotlightSermons;
  final Sermon? resumeSermon;
  final ValueChanged<Sermon> onPlaySermon;
  final ValueChanged<Sermon> onOpenDetail;

  @override
  State<HeroSpotlightCarousel> createState() => _HeroSpotlightCarouselState();
}

class _HeroSpotlightCarouselState extends State<HeroSpotlightCarousel> {
  late final PageController _pageController;
  int _currentPage = 0;
  Timer? _autoSlideTimer;

  List<Sermon> _buildSlides() {
    final slides = <Sermon>[];
    if (widget.resumeSermon != null) {
      slides.add(widget.resumeSermon!);
    }
    for (final s in widget.spotlightSermons) {
      if (!slides.any((existing) => existing.id == s.id)) {
        slides.add(s);
      }
      if (slides.length >= 5) break;
    }
    return slides;
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoTimer();
  }

  void _startAutoTimer() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final slides = _buildSlides();
      if (slides.length <= 1) return;
      // If user is on Slide 0 and it's a Resume card, don't yank it away automatically
      if (_currentPage == 0 && widget.resumeSermon != null) return;
      final nextPage = (_currentPage + 1) % slides.length;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _buildSlides();
    if (slides.isEmpty) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 232,
          child: PageView.builder(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            itemCount: slides.length,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) {
              final sermon = slides[index];
              final isResumeSlide =
                  widget.resumeSermon != null && sermon.id == widget.resumeSermon!.id;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: HeroResumeCard(
                  sermon: sermon,
                  forceSpotlightMode: !isResumeSlide,
                  onPlay: () => widget.onPlaySermon(sermon),
                  onOpenDetail: () => widget.onOpenDetail(sermon),
                ),
              );
            },
          ),
        ),
        if (slides.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(slides.length, (i) {
              final active = i == (_currentPage.clamp(0, slides.length - 1));
              return GestureDetector(
                onTap: () => _pageController.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3.5),
                  width: active ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.gold
                        : Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

/// Hero Spotlight / Resume Card at the top of Home.
/// Supports both "Continue Listening" mode (with progress bar & Resume CTA)
/// and "Featured Spotlight" mode (for fresh installs or featured carousel slides).
class HeroResumeCard extends StatelessWidget {
  const HeroResumeCard({
    super.key,
    required this.sermon,
    required this.onPlay,
    required this.onOpenDetail,
    this.forceSpotlightMode = false,
  });

  final Sermon sermon;
  final VoidCallback onPlay;
  final VoidCallback onOpenDetail;
  final bool forceSpotlightMode;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final progress = app.progressFor(sermon.id);
    final t = app.strings;
    final title = app.text(sermon.title);
    final series = app.seriesById(sermon.seriesId);
    final subtitle = series != null ? app.text(series.name) : app.text(sermon.speaker);

    final isResume = !forceSpotlightMode && progress != null && progress.isMeaningful;
    final positionSeconds = progress?.positionSeconds ?? 0;
    final totalSeconds = (progress?.durationSeconds ?? 0) > 0
        ? progress!.durationSeconds
        : sermon.durationSeconds;

    final topBadgeText = isResume
        ? t.continueListening
        : (sermon.flags.featured ? t.featured : t.latest);

    return Container(
      height: 232,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.lg),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPlay,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CoverImage(
                  path: app.asset(sermon.thumbnail),
                  borderRadius: BorderRadius.zero,
                  fallbackSeed: sermon.id.hashCode,
                ),
                const DecoratedBox(decoration: BoxDecoration(gradient: AppColors.heroScrim)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top badges row
                      Row(
                        children: [
                          StatusPill(
                            label: topBadgeText,
                            color: AppColors.gold,
                            icon: isResume
                                ? Icons.play_arrow_rounded
                                : Icons.auto_awesome_rounded,
                          ),
                          const Spacer(),
                          MediaBadge(sermon: sermon),
                        ],
                      ),
                      const Spacer(),
                      // Title & Series/Speaker subtitle
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppFonts.familyFor(title),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppFonts.familyFor(subtitle),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Progress bar (Resume mode) OR duration & play count metadata (Spotlight mode)
                      if (isResume) ...[
                        ThinProgress(
                          value: progress.fraction,
                          height: 4,
                          color: AppColors.gold,
                          background: Colors.white.withValues(alpha: 0.24),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${Fmt.clockFromSeconds(positionSeconds)} / ${Fmt.clockFromSeconds(totalSeconds)}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.82),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ] else
                        Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 12,
                              color: AppColors.goldSoft.withValues(alpha: 0.95),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              Fmt.duration(sermon.durationSeconds, t),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Icon(
                              Icons.headphones_rounded,
                              size: 12,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${Fmt.count(sermon.stats.playCount)} ${t.plays}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 10),
                      // Action Buttons Row — Full-width hit target + zero vertical text clipping
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: FilledButton.icon(
                                onPressed: onPlay,
                                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                                label: Text(
                                  isResume ? t.resume : t.play,
                                  maxLines: 1,
                                  overflow: TextOverflow.visible,
                                  style: TextStyle(
                                    fontFamily: AppFonts.familyFor(isResume ? t.resume : t.play),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    height: 1.1,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.gold,
                                  foregroundColor: const Color(0xFF22170A),
                                  minimumSize: const Size.fromHeight(44),
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  alignment: Alignment.center,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: Material(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                                side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                              ),
                              child: InkWell(
                                onTap: onOpenDetail,
                                borderRadius: BorderRadius.circular(13),
                                child: const Center(
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact horizontal rail card used for "Continue listening", "Latest", etc.
class RailCard extends StatelessWidget {
  const RailCard({
    super.key,
    required this.sermon,
    required this.onTap,
    this.width = 208,
    this.showProgress = true,
  });

  final Sermon sermon;
  final VoidCallback onTap;
  final double width;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = app.strings;
    final progress = showProgress ? app.progressFor(sermon.id) : null;
    final downloaded = app.isDownloadedPartly(sermon.id);
    final title = app.text(sermon.title);
    final series = app.seriesById(sermon.seriesId);
    final seriesLabel = series != null ? app.text(series.name) : app.text(sermon.speaker);

    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoverImage(
                    path: app.asset(sermon.thumbnail),
                    cacheHeight: 320,
                    borderRadius: BorderRadius.circular(Radii.md),
                    fallbackSeed: sermon.id.hashCode,
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Radii.md),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.5, 1.0],
                          colors: [Colors.transparent, Color(0xB3000000)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: MediaBadge(sermon: sermon, compact: true),
                  ),
                  if (sermon.flags.isNew)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: StatusPill(label: t.newBadge, color: AppColors.madder),
                    )
                  else if (downloaded)
                    const Positioned(
                      top: 8,
                      left: 8,
                      child: StatusPill(
                        label: 'OFFLINE',
                        color: AppColors.offlineBadge,
                        icon: Icons.download_done_rounded,
                      ),
                    ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            Fmt.clockFromSeconds(sermon.durationSeconds),
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (progress != null && progress.isMeaningful)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '${(progress.fraction * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.goldSoft,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.42),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.55),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  if (progress != null && progress.isMeaningful)
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 2,
                      child: ThinProgress(
                        value: progress.fraction,
                        height: 2.6,
                        color: AppColors.gold,
                        background: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: AppFonts.familyFor(title),
                fontWeight: FontWeight.w700,
                fontSize: 12.8,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$seriesLabel · ${Fmt.relativeDate(sermon.publishedAt, t)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10.2,
                height: 1.2,
                fontFamily: AppFonts.familyFor(seriesLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wide featured card used in the "Featured" horizontal strip.
class FeaturedCard extends StatelessWidget {
  const FeaturedCard({
    super.key,
    required this.sermon,
    required this.onTap,
    required this.onPlay,
  });

  final Sermon sermon;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = app.strings;
    final title = app.text(sermon.title);
    final series = app.seriesById(sermon.seriesId);
    final accent = series == null ? AppColors.gold : app.seriesAccent(series);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.lg),
      child: Container(
        height: 132,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.lg),
          color: theme.colorScheme.surface,
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoverImage(
                    path: app.asset(sermon.thumbnail),
                    cacheHeight: 260,
                    borderRadius: BorderRadius.circular(Radii.md),
                    fallbackSeed: sermon.id.hashCode,
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: MediaBadge(sermon: sermon, compact: true),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: GestureDetector(
                      onTap: onPlay,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: AppColors.gold,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 19,
                          color: Color(0xFF22170A),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (series != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        app.text(series.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.2,
                          fontWeight: FontWeight.w800,
                          color: accent,
                          fontFamily: AppFonts.familyFor(app.text(series.name)),
                        ),
                      ),
                    ),
                  const SizedBox(height: 5),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: AppFonts.familyFor(title),
                      fontWeight: FontWeight.w800,
                      fontSize: 13.6,
                      height: 1.24,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${Fmt.duration(sermon.durationSeconds, t)} · ${Fmt.count(sermon.stats.playCount)} ${t.plays}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 9.8),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width row used in Explore, Search, Library, Saved, and Series lists.
class SermonTile extends StatelessWidget {
  const SermonTile({
    super.key,
    required this.sermon,
    required this.onTap,
    this.trailing,
    this.showSeries = true,
    this.showDate = true,
    this.dense = false,
  });

  final Sermon sermon;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool showSeries;
  final bool showDate;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = app.strings;
    final progress = app.progressFor(sermon.id);
    final downloaded = app.isDownloadedPartly(sermon.id);
    final series = showSeries ? app.seriesById(sermon.seriesId) : null;
    final title = app.text(sermon.title);
    final thumbWidth = dense ? 104.0 : 120.0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.md),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: dense ? 6 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: thumbWidth,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverImage(
                      path: app.asset(sermon.thumbnail),
                      cacheHeight: 180,
                      borderRadius: BorderRadius.circular(10),
                      fallbackSeed: sermon.id.hashCode,
                    ),
                    Positioned(
                      left: 5,
                      bottom: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          Fmt.clockFromSeconds(sermon.durationSeconds),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    if (progress != null && progress.isMeaningful)
                      Positioned(
                        left: 5,
                        right: 5,
                        bottom: 2,
                        child: ThinProgress(
                          value: progress.fraction,
                          height: 2.4,
                          color: AppColors.gold,
                          background: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      MediaBadge(sermon: sermon, compact: true),
                      if (downloaded) ...[
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.download_done_rounded,
                          size: 13,
                          color: AppColors.offlineBadge,
                        ),
                      ],
                      if (sermon.flags.isNew) ...[
                        const SizedBox(width: 5),
                        StatusPill(label: t.newBadge, color: AppColors.madder),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: AppFonts.familyFor(title),
                      fontWeight: FontWeight.w700,
                      fontSize: dense ? 13 : 13.8,
                      height: 1.24,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (series != null) app.text(series.name),
                      if (showDate) Fmt.relativeDate(sermon.publishedAt, t),
                      '${Fmt.count(sermon.stats.playCount)} ${t.plays}',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 10.4,
                      fontFamily:
                      series == null ? null : AppFonts.familyFor(app.text(series.name)),
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 4),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
