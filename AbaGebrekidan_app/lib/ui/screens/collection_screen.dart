import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../services/ad_service.dart';
import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../components.dart';
import '../format.dart';
import '../widgets/ad_widgets.dart';
import '../widgets/sermon_cards.dart';
import 'detail_screen.dart';
import 'player_screen.dart';

/// A collection (series, category, or custom HomeSection) with a rich header
/// and a full list with integrated LevelPlay Native Ads.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({
    super.key,
    this.seriesId,
    this.categoryId,
    this.customSection,
  }) : assert(
  seriesId != null || categoryId != null || customSection != null,
  'Provide seriesId, categoryId, or customSection',
  );

  final String? seriesId;
  final String? categoryId;
  final HomeSection? customSection;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final adService = context.watch<AdService>();
    final t = app.strings;
    final theme = Theme.of(context);

    final series = seriesId == null ? null : app.seriesById(seriesId!);
    final category = categoryId == null ? null : app.categoryById(categoryId!);
    final List<Sermon> items = customSection != null
        ? app.sermonsForHomeSection(customSection!)
        : seriesId != null
        ? app.sermonsInSeries(seriesId!)
        : categoryId != null
        ? app.sermonsInCategory(categoryId!)
        : const <Sermon>[];

    final title = customSection != null
        ? app.text(customSection!.title)
        : series != null
        ? app.text(series.name)
        : category != null
        ? app.text(category.name)
        : t.navExplore;

    final rawDescription = customSection?.subtitle != null
        ? app.text(customSection!.subtitle!)
        : series != null
        ? app.text(series.description)
        : null;
    final description =
    (rawDescription != null && rawDescription.trim().isNotEmpty)
        ? rawDescription.trim()
        : null;

    final accent = customSection != null
        ? app.parseHexColor(customSection!.accentHex)
        : series != null
        ? app.seriesAccent(series)
        : theme.colorScheme.primary;

    final totalSeconds = items.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    final showAds = adService.showNativeAds && items.isNotEmpty;
    final interval = adService.nativeAdInterval.clamp(2, 20);
    // Place one native ad after every `interval` sermons
    final adCount = showAds ? (items.length ~/ interval) : 0;
    final totalRows = items.length + adCount;
    final stride = interval + 1;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: description != null ? 192 : 148,
            backgroundColor: theme.colorScheme.surface,
            surfaceTintColor: Colors.transparent,
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.pin,
              titlePadding: const EdgeInsets.only(
                left: 52,
                bottom: 14,
                right: 18,
              ),
              title: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFamily: AppFonts.familyFor(title),
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              background: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.34),
                      theme.colorScheme.surface.withValues(alpha: 0.0),
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 44, 18, 46),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (description != null) ...[
                          Flexible(
                            child: Text(
                              description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11.4,
                                height: 1.4,
                                fontFamily: AppFonts.familyFor(description),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Row(
                          children: [
                            Icon(Icons.queue_music_rounded, size: 12, color: accent),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${items.length} ${t.sermonLabel.toLowerCase()} · ${Fmt.duration(totalSeconds, t)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.inbox_outlined,
                title: t.noSermonsHere,
                message: t.tryOtherCategory,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
              sliver: SliverList.builder(
                itemCount: totalRows,
                itemBuilder: (context, rowIndex) {
                  // Every `stride`-th row (e.g., index 4, 9, 14 when interval=4) is a Native Ad slot
                  if (showAds && (rowIndex + 1) % stride == 0) {
                    final slot = rowIndex ~/ stride;
                    return NativeAdSermonRow(
                      key: ValueKey('collection_native_ad_$slot'),
                      slotIndex: slot,
                    );
                  }

                  final itemIndex =
                  showAds ? rowIndex - (rowIndex ~/ stride) : rowIndex;
                  if (itemIndex < 0 || itemIndex >= items.length) {
                    return const SizedBox.shrink();
                  }
                  final sermon = items[itemIndex];

                  return Column(
                    key: ValueKey('collection_sermon_${sermon.id}'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (itemIndex > 0)
                        Divider(
                          height: 1,
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      FadeSlideIn(
                        delay: Duration(milliseconds: (itemIndex * 24).clamp(0, 300)),
                        child: SermonTile(
                          sermon: sermon,
                          showSeries: seriesId == null,
                          onTap: () => _openDetail(context, sermon),
                          trailing: IconButton(
                            onPressed: () => _play(context, app, sermon, items),
                            icon: Icon(
                              Icons.play_circle_fill_rounded,
                              size: 30,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  static Future<void> _openDetail(BuildContext context, Sermon sermon) async {
    await context.read<AdService>().recordSermonInteraction(context);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SermonDetailScreen(sermon: sermon),
      ),
    );
  }

  static Future<void> _play(
      BuildContext context,
      AppState app,
      Sermon sermon,
      List<Sermon> queue,
      ) async {
    await context.read<AdService>().recordSermonInteraction(context);
    if (!context.mounted) return;
    final playback = context.read<PlaybackController>();
    app.recordListen(sermon.id);
    await playback.open(sermon, preferredKind: app.preferredKind(sermon), autoplay: true);
    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerScreen(
            sermon: sermon,
            initialKind: playback.kind,
            siblingQueue: queue,
          ),
        ),
      );
    }
  }
}
