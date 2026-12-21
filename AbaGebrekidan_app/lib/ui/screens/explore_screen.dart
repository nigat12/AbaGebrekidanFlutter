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
import 'home_screen.dart' show categoryIcon;
import 'player_screen.dart';
import 'search_screen.dart';

enum SermonSort { newest, popular, shortest, longest, oldest, az }

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    this.pushed = false,
    this.initialSort = SermonSort.newest,
    this.initialCategoryId,
    this.initialSeriesId,
  });

  final bool pushed;
  final SermonSort initialSort;
  final String? initialCategoryId;
  final String? initialSeriesId;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late SermonSort _sort;
  String? _categoryId;
  String? _seriesId;
  bool _gridView = false;

  @override
  void initState() {
    super.initState();
    _sort = widget.initialSort;
    _categoryId = widget.initialCategoryId;
    _seriesId = widget.initialSeriesId;
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSort != widget.initialSort) {
      _sort = widget.initialSort;
    }
    if (oldWidget.initialCategoryId != widget.initialCategoryId) {
      _categoryId = widget.initialCategoryId;
    }
    if (oldWidget.initialSeriesId != widget.initialSeriesId) {
      _seriesId = widget.initialSeriesId;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final adService = context.watch<AdService>();
    final t = app.strings;
    final theme = Theme.of(context);
    final items = _applyFilters(app);
    final activeSeries = _seriesId != null ? app.seriesById(_seriesId!) : null;
    final hasActiveFilters = _categoryId != null || _seriesId != null;

    return Scaffold(
      appBar: AppBar(
        leading: widget.pushed ? const BackButton() : null,
        automaticallyImplyLeading: widget.pushed,
        title: Text(
          t.navExplore,
          style: TextStyle(
            fontFamily: AppFonts.familyFor(t.navExplore),
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SearchScreen()),
            ),
            icon: const Icon(Icons.search_rounded),
            tooltip: t.searchHint,
          ),
          IconButton(
            onPressed: () => setState(() => _gridView = !_gridView),
            icon: Icon(_gridView ? Icons.view_agenda_outlined : Icons.grid_view_rounded),
            tooltip: _gridView ? 'List view' : 'Grid view',
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Single Clean Horizontal Category Filter Rail
          if (app.categories.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _CategoryFilterChip(
                      label: t.allCategories,
                      icon: Icons.apps_rounded,
                      selected: _categoryId == null,
                      onTap: () => setState(() => _categoryId = null),
                    ),
                    for (final cat in app.categories)
                      _CategoryFilterChip(
                        label: app.text(cat.name),
                        icon: categoryIcon(cat.icon),
                        selected: _categoryId == cat.id,
                        onTap: () => setState(
                              () => _categoryId = _categoryId == cat.id ? null : cat.id,
                        ),
                      ),
                  ],
                ),
              ),
            ),

          // 2. Unified Toolbar: Result Count + Active Filter Reset (Left) & Sort Trigger Pill (Right)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    '${items.length} ${t.showingResults}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (activeSeries != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.queue_music_rounded,
                            size: 12,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              app.text(activeSeries.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onPrimaryContainer,
                                fontFamily: AppFonts.familyFor(app.text(activeSeries.name)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (hasActiveFilters) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => setState(() {
                      _categoryId = null;
                      _seriesId = null;
                    }),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Text(
                        t.filterReset,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary,
                          fontFamily: AppFonts.familyFor(t.filterReset),
                        ),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                _SortSelectorButton(
                  label: _labelFor(app, _sort),
                  icon: _iconFor(_sort),
                  isNonDefault: _sort != SermonSort.newest,
                  onTap: () => _showSortSheet(context, app),
                ),
              ],
            ),
          ),

          Divider(
            height: 1,
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),

          // 3. Sermon Results (List or Grid)
          Expanded(
            child: items.isEmpty
                ? EmptyState(
              icon: Icons.search_off_rounded,
              title: t.searchEmpty,
              message: t.searchEmptyHint,
              actionLabel: t.filterReset,
              onAction: () => setState(() {
                _categoryId = null;
                _seriesId = null;
                _sort = SermonSort.newest;
              }),
            )
                : _gridView
                ? GridView.builder(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 3 : 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.05,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final sermon = items[index];
                return RailCard(
                  sermon: sermon,
                  width: double.infinity,
                  onTap: () => _openDetail(context, sermon),
                );
              },
            )
                : _buildListWithNativeAds(context, app, adService, items),
          ),
        ],
      ),
    );
  }

  Widget _buildListWithNativeAds(
      BuildContext context,
      AppState app,
      AdService adService,
      List<Sermon> items,
      ) {
    final theme = Theme.of(context);
    final showAds = adService.showNativeAds && items.isNotEmpty;
    final interval = adService.nativeAdInterval.clamp(2, 20);
    final stride = interval + 1;
    final adCount = showAds ? (items.length ~/ interval) : 0;
    final totalRows = items.length + adCount;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      itemCount: totalRows,
      itemBuilder: (context, rowIndex) {
        if (showAds && (rowIndex + 1) % stride == 0) {
          final slotIndex = rowIndex ~/ stride;
          return NativeAdSermonRow(
            key: ValueKey('explore_native_ad_${_categoryId ?? "all"}_${_sort.name}_$slotIndex'),
            slotIndex: slotIndex,
          );
        }

        final itemIndex = showAds ? rowIndex - (rowIndex ~/ stride) : rowIndex;
        if (itemIndex < 0 || itemIndex >= items.length) {
          return const SizedBox.shrink();
        }
        final sermon = items[itemIndex];

        return Column(
          key: ValueKey('explore_sermon_${sermon.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (itemIndex > 0)
              Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
              ),
            FadeSlideIn(
              delay: Duration(milliseconds: (itemIndex * 20).clamp(0, 280)),
              child: SermonTile(
                sermon: sermon,
                onTap: () => _openDetail(context, sermon),
                trailing: IconButton(
                  onPressed: () => _play(context, app, sermon, items),
                  icon: Icon(
                    Icons.play_circle_fill_rounded,
                    size: 30,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Sermon> _applyFilters(AppState app) {
    final items = app.allSermons
        .where((s) => _categoryId == null || s.categoryIds.contains(_categoryId))
        .where((s) => _seriesId == null || s.seriesId == _seriesId)
        .toList();

    switch (_sort) {
      case SermonSort.newest:
        items.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
      case SermonSort.oldest:
        items.sort((a, b) => a.publishedAt.compareTo(b.publishedAt));
      case SermonSort.popular:
        items.sort((a, b) => b.stats.playCount.compareTo(a.stats.playCount));
      case SermonSort.shortest:
        items.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
      case SermonSort.longest:
        items.sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
      case SermonSort.az:
        final am = app.isAmharic;
        items.sort(
              (a, b) => am ? a.title.am.compareTo(b.title.am) : a.title.en.compareTo(b.title.en),
        );
    }
    return items;
  }

  String _labelFor(AppState app, SermonSort option) {
    final t = app.strings;
    return switch (option) {
      SermonSort.newest => t.sortNewest,
      SermonSort.popular => t.sortPopular,
      SermonSort.shortest => t.sortShortest,
      SermonSort.longest => t.sortLongest,
      SermonSort.oldest => t.sortOldest,
      SermonSort.az => t.sortAZ,
    };
  }

  IconData _iconFor(SermonSort option) {
    return switch (option) {
      SermonSort.newest => Icons.fiber_new_rounded,
      SermonSort.popular => Icons.local_fire_department_rounded,
      SermonSort.shortest => Icons.bolt_rounded,
      SermonSort.longest => Icons.schedule_rounded,
      SermonSort.oldest => Icons.history_rounded,
      SermonSort.az => Icons.sort_by_alpha_rounded,
    };
  }

  void _showSortSheet(BuildContext context, AppState app) {
    final t = app.strings;
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Row(
                  children: [
                    Text(
                      t.sortLabel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFamily: AppFonts.familyFor(t.sortLabel),
                      ),
                    ),
                    const Spacer(),
                    if (_sort != SermonSort.newest ||
                        _categoryId != null ||
                        _seriesId != null)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _sort = SermonSort.newest;
                            _categoryId = null;
                            _seriesId = null;
                          });
                          Navigator.of(sheetContext).pop();
                        },
                        child: Text(t.filterReset),
                      ),
                  ],
                ),
              ),
              for (final option in SermonSort.values)
                Builder(
                  builder: (context) {
                    final selected = _sort == option;
                    final label = _labelFor(app, option);
                    return ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: selected
                          ? theme.colorScheme.primary.withValues(alpha: 0.12)
                          : null,
                      leading: Icon(
                        _iconFor(option),
                        size: 20,
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        label,
                        style: TextStyle(
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                          fontFamily: AppFonts.familyFor(label),
                        ),
                      ),
                      trailing: selected
                          ? Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: theme.colorScheme.primary,
                      )
                          : null,
                      onTap: () {
                        setState(() => _sort = option);
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _openDetail(BuildContext context, Sermon sermon) async {
    await context.read<AdService>().recordSermonInteraction(context);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SermonDetailScreen(sermon: sermon)),
    );
  }

  static Future<void> _play(
      BuildContext context,
      AppState app,
      Sermon sermon,
      List<Sermon> currentList,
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
            siblingQueue: currentList,
          ),
        ),
      );
    }
  }
}

/// Primary horizontal filter chip for Categories.
class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? Colors.transparent : theme.colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13.5, color: fg),
                const SizedBox(width: 5.5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.2,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: fg,
                  fontFamily: AppFonts.familyFor(label),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact, tactile Sort selector button in the results toolbar.
class _SortSelectorButton extends StatelessWidget {
  const _SortSelectorButton({
    required this.label,
    required this.icon,
    required this.isNonDefault,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isNonDefault;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isNonDefault
              ? theme.colorScheme.primary.withValues(alpha: 0.12)
              : theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isNonDefault
                ? theme.colorScheme.primary.withValues(alpha: 0.4)
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w800,
                fontFamily: AppFonts.familyFor(label),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
