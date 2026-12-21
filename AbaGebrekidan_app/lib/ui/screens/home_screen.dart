import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../services/ad_service.dart';
import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../components.dart';
import '../format.dart';
import '../screens/player_screen.dart';
import '../widgets/cover_image.dart';
import '../widgets/sermon_cards.dart';
import 'collection_screen.dart';
import 'detail_screen.dart';
import 'explore_screen.dart';
import 'library_screen.dart';
import 'search_screen.dart';

/// Home: the "what do I listen to now" surface, powered by a smart top
/// HeroSpotlightCarousel (handles fresh install vs. returning user),
/// personalised rails, and dynamic backend-defined `homeSections`.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Minimum number of items before a section displays a "See All" button.
  static const int _minItemsForSeeAll = 5;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);
    final resume = app.lastUnfinished;
    // Exclude the top hero `resume` item from the Continue Listening rail right
    // below it so the same sermon doesn't appear twice back-to-back.
    final continueItems = app.continueListening
        .where((s) => s.id != resume?.id)
        .take(8)
        .toList();
    final listenAgain = app.listenAgain.take(8).toList();
    final featured = app.featuredSermons;
    final latest = app.latestSermons(limit: 10);
    final popular = app.popularSermons(limit: 10);
    final customSections = app.homeSections;

    // Spotlight slides for the top Hero Carousel (Featured first, fallback to Latest)
    final spotlightSlides = featured.isNotEmpty ? featured : latest.take(5).toList();

    final greeting = _greeting(t);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: app.retry,
        edgeOffset: 96,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverAppBar(
              pinned: true,
              floating: false,
              toolbarHeight: 62,
              backgroundColor: theme.colorScheme.surface.withValues(alpha: 0.92),
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsets.only(left: 20, bottom: 14),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        gradient: AppColors.goldGradient,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        size: 16,
                        color: Color(0xFF22170A),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      t.appName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFamily: AppFonts.familyFor(t.appName),
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                _LanguageToggle(),
                IconButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const SearchScreen()),
                  ),
                  icon: const Icon(Icons.search_rounded),
                  tooltip: t.searchHint,
                ),
                const SizedBox(width: 6),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: pagePadding(context).copyWith(top: 6, bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: AppFonts.familyFor(greeting),
                        fontSize: 11.5,
                        letterSpacing: 0.2,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.homeSubtitle,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontFamily: AppFonts.familyFor(t.homeSubtitle),
                        fontWeight: FontWeight.w800,
                        height: 1.22,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 1. Top Hero Spotlight Carousel
            if (resume != null || spotlightSlides.isNotEmpty)
              SliverPadding(
                padding: pagePadding(context).copyWith(top: 14, bottom: 10),
                sliver: SliverToBoxAdapter(
                  child: FadeSlideIn(
                    child: HeroSpotlightCarousel(
                      resumeSermon: resume,
                      spotlightSermons: spotlightSlides,
                      onPlaySermon: (sermon) => _play(context, sermon),
                      onOpenDetail: (sermon) => _openDetail(context, sermon),
                    ),
                  ),
                ),
              ),

            // 2. Continue Listening
            if (continueItems.isNotEmpty)
              SliverToBoxAdapter(
                child: _RailSection(
                  title: t.continueListening,
                  icon: Icons.play_circle_outline_rounded,
                  actionLabel: continueItems.length >= 3 ? t.seeAll : null,
                  onAction: continueItems.length >= 3
                      ? () => _openLibrary(context, LibraryTab.continueListening)
                      : null,
                  height: 176,
                  itemCount: continueItems.length,
                  itemBuilder: (context, index) => Padding(
                    padding: EdgeInsets.only(
                      left: index == 0 ? _hPad(context) : 0,
                      right: index == continueItems.length - 1 ? _hPad(context) : 12,
                    ),
                    child: RailCard(
                      sermon: continueItems[index],
                      width: _railWidth(context),
                      onTap: () => _openDetail(context, continueItems[index]),
                    ),
                  ),
                ),
              ),

            // 3. Categories Strip
            if (app.categories.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: SectionHeader(
                  title: t.categories,
                  icon: Icons.grid_view_rounded,
                ).withPagePadding(context),
              ),
              SliverPadding(
                padding: pagePadding(context).copyWith(bottom: 18),
                sliver: SliverToBoxAdapter(child: _CategoryStrip()),
              ),
            ],

            // 4. Custom Backend-Driven Home Sections (from sibkets.php -> homeSections)
            for (final section in customSections)
              SliverToBoxAdapter(
                child: _CustomHomeSectionWidget(
                  section: section,
                  onOpenSermon: (sermon) => _openDetail(context, sermon),
                  onPlaySermon: (sermon) => _play(context, sermon),
                ),
              ),

            // 5. Latest Releases
            if (latest.isNotEmpty)
              SliverToBoxAdapter(
                child: _RailSection(
                  title: t.latest,
                  icon: Icons.fiber_new_rounded,
                  actionLabel: latest.length >= _minItemsForSeeAll ? t.seeAll : null,
                  onAction: latest.length >= _minItemsForSeeAll
                      ? () => _openExplore(context, sort: SermonSort.newest)
                      : null,
                  height: 176,
                  itemCount: latest.length,
                  itemBuilder: (context, index) => Padding(
                    padding: EdgeInsets.only(
                      left: index == 0 ? _hPad(context) : 0,
                      right: index == latest.length - 1 ? _hPad(context) : 12,
                    ),
                    child: RailCard(
                      sermon: latest[index],
                      width: _railWidth(context),
                      onTap: () => _openDetail(context, latest[index]),
                    ),
                  ),
                ),
              ),

            // 6. Popular Sermons
            if (popular.isNotEmpty)
              SliverToBoxAdapter(
                child: _RailSection(
                  title: t.popular,
                  icon: Icons.local_fire_department_rounded,
                  accent: AppColors.madder,
                  actionLabel: popular.length >= _minItemsForSeeAll ? t.seeAll : null,
                  onAction: popular.length >= _minItemsForSeeAll
                      ? () => _openExplore(context, sort: SermonSort.popular)
                      : null,
                  height: 176,
                  itemCount: popular.length,
                  itemBuilder: (context, index) => Padding(
                    padding: EdgeInsets.only(
                      left: index == 0 ? _hPad(context) : 0,
                      right: index == popular.length - 1 ? _hPad(context) : 12,
                    ),
                    child: RailCard(
                      sermon: popular[index],
                      width: _railWidth(context),
                      onTap: () => _openDetail(context, popular[index]),
                    ),
                  ),
                ),
              ),

            // 7. Listen Again
            if (listenAgain.isNotEmpty)
              SliverToBoxAdapter(
                child: _RailSection(
                  title: t.listenAgain,
                  icon: Icons.replay_rounded,
                  height: 176,
                  itemCount: listenAgain.length,
                  itemBuilder: (context, index) => Padding(
                    padding: EdgeInsets.only(
                      left: index == 0 ? _hPad(context) : 0,
                      right: index == listenAgain.length - 1 ? _hPad(context) : 12,
                    ),
                    child: RailCard(
                      sermon: listenAgain[index],
                      width: _railWidth(context),
                      onTap: () => _openDetail(context, listenAgain[index]),
                    ),
                  ),
                ),
              ),

            // 8. Series Rows
            if (app.seriesList.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: SectionHeader(
                  title: t.series,
                  icon: Icons.queue_music_rounded,
                ).withPagePadding(context),
              ),
              SliverPadding(
                padding: pagePadding(context).copyWith(bottom: 24),
                sliver: SliverList.separated(
                  itemCount: app.seriesList.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _SeriesRow(series: app.seriesList[index]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static double _hPad(BuildContext context) => pagePadding(context).left;
  static double _railWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width > 900 ? 268 : (width > 600 ? 244 : 208);
  }

  static double _featuredWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width > 900 ? 400 : (width > 600 ? 370 : width - 76);
  }

  static String _greeting(dynamic t) {
    final hour = DateTime.now().hour;
    if (hour < 12) return t.greetingMorning as String;
    if (hour < 18) return t.greetingAfternoon as String;
    return t.greetingEvening as String;
  }

  static Future<void> _play(BuildContext context, Sermon sermon) async {
    final adService = context.read<AdService>();
    await adService.recordSermonInteraction(context);
    if (!context.mounted) return;

    final playback = context.read<PlaybackController>();
    final app = context.read<AppState>();
    app.recordListen(sermon.id);
    await playback.open(sermon, preferredKind: app.preferredKind(sermon), autoplay: true);
    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerScreen(
            sermon: sermon,
            initialKind: playback.kind,
            siblingQueue: app.sermonsInSeries(sermon.seriesId),
          ),
        ),
      );
    }
  }

  static Future<void> _openDetail(BuildContext context, Sermon sermon) async {
    final adService = context.read<AdService>();
    await adService.recordSermonInteraction(context);
    if (!context.mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SermonDetailScreen(sermon: sermon)),
    );
  }

  static void _openExplore(BuildContext context, {SermonSort sort = SermonSort.newest}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExploreScreen(pushed: true, initialSort: sort),
      ),
    );
  }

  static void _openLibrary(BuildContext context, LibraryTab tab) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LibraryScreen(initialTab: tab, pushed: true)),
    );
  }
}

/// Renders a custom section configured in `sibkets.php -> homeSections`.
class _CustomHomeSectionWidget extends StatelessWidget {
  const _CustomHomeSectionWidget({
    required this.section,
    required this.onOpenSermon,
    required this.onPlaySermon,
  });

  final HomeSection section;
  final ValueChanged<Sermon> onOpenSermon;
  final ValueChanged<Sermon> onPlaySermon;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = app.sermonsForHomeSection(section);
    if (items.isEmpty) return const SizedBox.shrink();

    final t = app.strings;
    final title = app.text(section.title);
    final subtitle = section.subtitle == null ? null : app.text(section.subtitle!);
    final accent = app.parseHexColor(section.accentHex);
    final showSeeAll = items.length >= HomeScreen._minItemsForSeeAll;

    void openCollection() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CollectionScreen(customSection: section),
        ),
      );
    }

    if (section.style == 'featured') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: title,
            subtitle: subtitle,
            icon: Icons.auto_awesome_motion_rounded,
            accent: accent,
            actionLabel: showSeeAll ? t.seeAll : null,
            onAction: showSeeAll ? openCollection : null,
          ).withPagePadding(context),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: HomeScreen._hPad(context)),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final sermon = items[index];
                return SizedBox(
                  width: HomeScreen._featuredWidth(context),
                  child: FeaturedCard(
                    sermon: sermon,
                    onTap: () => onOpenSermon(sermon),
                    onPlay: () => onPlaySermon(sermon),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
        ],
      );
    }

    return _RailSection(
      title: title,
      subtitle: subtitle,
      icon: Icons.collections_bookmark_rounded,
      accent: accent,
      actionLabel: showSeeAll ? t.seeAll : null,
      onAction: showSeeAll ? openCollection : null,
      height: 176,
      itemCount: items.length,
      itemBuilder: (context, index) => Padding(
        padding: EdgeInsets.only(
          left: index == 0 ? HomeScreen._hPad(context) : 0,
          right: index == items.length - 1 ? HomeScreen._hPad(context) : 12,
        ),
        child: RailCard(
          sermon: items[index],
          width: HomeScreen._railWidth(context),
          onTap: () => onOpenSermon(items[index]),
        ),
      ),
    );
  }
}

class _RailSection extends StatelessWidget {
  const _RailSection({
    required this.title,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.subtitle,
    this.icon,
    this.accent,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? accent;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: title,
          subtitle: subtitle,
          icon: icon,
          accent: accent,
          actionLabel: actionLabel,
          onAction: onAction,
        ).withPagePadding(context),
        SizedBox(
          height: height,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}

class _CategoryStrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: app.categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final category = app.categories[index];
          final label = app.text(category.name);
          final color = _categoryColor(index);
          return InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CollectionScreen(categoryId: category.id),
              ),
            ),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 92,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TintedIcon(
                    icon: categoryIcon(category.icon),
                    color: color,
                    size: 38,
                    iconSize: 18,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 9.8,
                      fontFamily: AppFonts.familyFor(label),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static Color _categoryColor(int index) {
    const colors = [
      AppColors.gold,
      AppColors.teal,
      Color(0xFF7C9BD6),
      AppColors.madder,
      Color(0xFF9B7EDE),
      Color(0xFFD98B9E),
      Color(0xFF6FA8DC),
      Color(0xFFB5A642),
      Color(0xFF8FB996),
      Color(0xFFC99A6B),
    ];
    return colors[index % colors.length];
  }
}

class _SeriesRow extends StatelessWidget {
  const _SeriesRow({required this.series});

  final Series series;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = app.strings;
    final name = app.text(series.name);
    final items = app.sermonsInSeries(series.id);
    if (items.isEmpty) return const SizedBox.shrink();
    final accent = app.seriesAccent(series);

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => CollectionScreen(seriesId: series.id)),
      ),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              height: 60,
              child: Stack(
                children: [
                  for (var i = 0; i < (items.length >= 2 ? 2 : 1); i++)
                    Positioned(
                      left: i * 14.0,
                      top: i * 5.0,
                      child: SizedBox(
                        width: 58,
                        height: 48,
                        child: CoverImage(
                          path: app.asset(items[i].thumbnail),
                          cacheHeight: 120,
                          borderRadius: BorderRadius.circular(9),
                          fallbackSeed: items[i].id.hashCode,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFamily: AppFonts.familyFor(name),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${items.length} ${t.sermonLabel.toLowerCase()}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 9.8,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.chevron_right_rounded, size: 18, color: accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageToggle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isAm = app.isAmharic;
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: Tooltip(
        message: app.strings.contentLanguage,
        child: InkWell(
          onTap: app.toggleLanguage,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.translate_rounded, size: 13),
                const SizedBox(width: 4),
                Text(
                  isAm ? 'አማ' : 'EN',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    fontFamily: isAm ? AppFonts.ethiopic : AppFonts.latin,
                    letterSpacing: 0.3,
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

IconData categoryIcon(String key) {
  switch (key) {
    case 'prayer':
      return Icons.self_improvement_rounded;
    case 'fasting':
      return Icons.nightlight_round;
    case 'faith':
      return Icons.auto_awesome_rounded;
    case 'repentance':
      return Icons.refresh_rounded;
    case 'saints':
      return Icons.people_alt_rounded;
    case 'mary':
      return Icons.favorite_rounded;
    case 'feasts':
      return Icons.celebration_rounded;
    case 'scripture':
      return Icons.menu_book_rounded;
    case 'communion':
      return Icons.local_dining_rounded;
    case 'family':
      return Icons.family_restroom_rounded;
    default:
      return Icons.church_rounded;
  }
}

extension _PagePad on Widget {
  Widget withPagePadding(BuildContext context) {
    return Padding(
      padding: pagePadding(context).copyWith(top: 2, bottom: 10),
      child: this,
    );
  }
}
