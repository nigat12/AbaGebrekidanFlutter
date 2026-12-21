import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../services/ad_service.dart';
import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../components.dart';
import '../format.dart';
import '../widgets/sermon_cards.dart';
import 'detail_screen.dart';
import 'explore_screen.dart';
import 'library_tab.dart';
import 'player_screen.dart';

export 'library_tab.dart';

/// Library: everything the listener has saved, played or half-finished.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    this.initialTab = LibraryTab.history,
    this.pushed = false,
  });

  final LibraryTab initialTab;
  final bool pushed;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> with SingleTickerProviderStateMixin {
  late TabController _controller;

  @override
  void initState() {
    super.initState();
    final idx = LibraryTab.values.indexOf(widget.initialTab);
    _controller = TabController(
      length: 3,
      vsync: this,
      initialIndex: idx >= 0 ? idx : 0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);

    final favourites = app.favouriteSermons;
    final history = app.recentlyPlayed;
    final continueItems = app.continueListening;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.pushed,
        title: Text(
          t.yourLibrary,
          style: TextStyle(fontFamily: AppFonts.familyFor(t.yourLibrary)),
        ),
        bottom: TabBar(
          controller: _controller,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          tabs: [
            Tab(text: t.tabFavourites),
            Tab(text: t.tabHistory),
            Tab(text: t.continueBtn),
          ],
        ),
      ),
      body: TabBarView(
        controller: _controller,
        children: [
          _SermonList(
            sermons: favourites,
            emptyIcon: Icons.favorite_border_rounded,
            emptyTitle: t.libraryEmpty,
            emptyMessage: t.libraryEmptyHint,
            onBrowse: () => _goExplore(context),
          ),
          _SermonList(
            sermons: history,
            emptyIcon: Icons.history_rounded,
            emptyTitle: t.emptyHistory,
            emptyMessage: t.libraryEmptyHint,
            onBrowse: () => _goExplore(context),
            showProgress: true,
          ),
          _SermonList(
            sermons: continueItems,
            emptyIcon: Icons.play_circle_outline_rounded,
            emptyTitle: t.allCaughtUp,
            emptyMessage: t.libraryEmptyHint,
            onBrowse: () => _goExplore(context),
            showProgress: true,
          ),
        ],
      ),
      floatingActionButton: history.isEmpty
          ? null
          : FloatingActionButton.small(
        backgroundColor: theme.colorScheme.surfaceContainerHigh,
        foregroundColor: theme.colorScheme.onSurfaceVariant,
        onPressed: () => _confirmClear(context, app),
        tooltip: t.clearHistory,
        child: const Icon(Icons.delete_sweep_rounded, size: 19),
      ),
    );
  }

  void _goExplore(BuildContext context) {
    if (widget.pushed) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ExploreScreen(pushed: true)),
      );
    }
  }

  Future<void> _confirmClear(BuildContext context, AppState app) async {
    final t = app.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.clearHistory),
        content: Text(t.clearHistoryConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(t.clear),
          ),
        ],
      ),
    );
    if (confirmed == true) await app.clearHistory();
  }
}

class _SermonList extends StatelessWidget {
  const _SermonList({
    required this.sermons,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onBrowse,
    this.showProgress = false,
  });

  final List<Sermon> sermons;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final VoidCallback onBrowse;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);

    if (sermons.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.62,
          child: EmptyState(
            icon: emptyIcon,
            title: emptyTitle,
            message: emptyMessage,
            actionLabel: t.browseSermons,
            onAction: onBrowse,
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 90),
      itemCount: sermons.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
      ),
      itemBuilder: (context, index) {
        final sermon = sermons[index];
        return FadeSlideIn(
          delay: Duration(milliseconds: (index * 22).clamp(0, 280)),
          child: SermonTile(
            sermon: sermon,
            showSeries: false,
            onTap: () => _openDetail(context, sermon),
            trailing: IconButton(
              onPressed: () => _play(context, app, sermon, sermons),
              icon: Icon(
                Icons.play_circle_fill_rounded,
                size: 30,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        );
      },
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

/// Used by Home when deep-linking to a specific library tab.
extension LibraryTabLabel on LibraryTab {
  String label(AppState app) => switch (this) {
    LibraryTab.favourites => app.strings.tabFavourites,
    LibraryTab.history => app.strings.tabHistory,
    LibraryTab.continueListening => app.strings.continueBtn,
  };
}

String progressLabel(AppState app, Sermon sermon) {
  final progress = app.progressFor(sermon.id);
  if (progress == null) return Fmt.duration(sermon.durationSeconds, app.strings);
  return '${Fmt.clockFromSeconds(progress.positionSeconds)} / ${Fmt.clockFromSeconds(progress.durationSeconds)}';
}
