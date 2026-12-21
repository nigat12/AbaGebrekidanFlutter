import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../services/ad_service.dart';
import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../components.dart';
import '../widgets/ad_widgets.dart';
import '../widgets/sermon_cards.dart';
import 'detail_screen.dart';
import 'player_screen.dart';

/// Search across titles, descriptions, tags, scripture and series — in both
/// languages, so Amharic content is findable from the English UI and vice versa.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final adService = context.watch<AdService>();
    final t = app.strings;
    final theme = Theme.of(context);
    final results = app.search(_query);

    final showAds = adService.showNativeAds && results.isNotEmpty;
    final interval = adService.nativeAdInterval.clamp(2, 20);
    final stride = interval + 1;
    final adCount = showAds ? (results.length ~/ interval) : 0;
    final totalRows = results.length + adCount;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          focusNode: _focus,
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _query = value),
          onSubmitted: app.rememberSearch,
          style: theme.textTheme.bodyLarge?.copyWith(fontSize: 14),
          decoration: InputDecoration(
            hintText: t.searchHint,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(fontSize: 13.4),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
              onPressed: () {
                _controller.clear();
                setState(() => _query = '');
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ),
        ),
      ),
      body: _query.trim().length < 2
          ? _Suggestions(
        onPick: (value) {
          _controller.text = value;
          setState(() => _query = value);
          app.rememberSearch(value);
        },
      )
          : results.isEmpty
          ? EmptyState(
        icon: Icons.search_off_rounded,
        title: t.searchEmpty,
        message: t.searchEmptyHint,
      )
          : ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        itemCount: totalRows,
        itemBuilder: (context, rowIndex) {
          if (showAds && (rowIndex + 1) % stride == 0) {
            final slot = rowIndex ~/ stride;
            return NativeAdSermonRow(
              key: ValueKey('search_native_ad_$slot'),
              slotIndex: slot,
            );
          }

          final itemIndex =
          showAds ? rowIndex - (rowIndex ~/ stride) : rowIndex;
          if (itemIndex < 0 || itemIndex >= results.length) {
            return const SizedBox.shrink();
          }
          final sermon = results[itemIndex];

          return Column(
            key: ValueKey('search_sermon_${sermon.id}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              if (itemIndex > 0)
                Divider(
                  height: 1,
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              SermonTile(
                sermon: sermon,
                onTap: () => _openDetail(context, app, sermon),
                trailing: IconButton(
                  onPressed: () => _play(context, app, sermon, results),
                  icon: Icon(
                    Icons.play_circle_fill_rounded,
                    size: 30,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openDetail(BuildContext context, AppState app, Sermon sermon) async {
    app.rememberSearch(_query);
    await context.read<AdService>().recordSermonInteraction(context);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SermonDetailScreen(sermon: sermon)),
    );
  }

  Future<void> _play(
      BuildContext context,
      AppState app,
      Sermon sermon,
      List<Sermon> resultsQueue,
      ) async {
    app.rememberSearch(_query);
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
            siblingQueue: resultsQueue,
          ),
        ),
      );
    }
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
      children: [
        if (app.recentSearches.isNotEmpty) ...[
          Row(
            children: [
              Text(
                t.recentSearches,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              TextButton(
                onPressed: app.clearRecentSearches,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(t.clear, style: const TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: app.recentSearches
                .map(
                  (value) => ActionChip(
                label: Text(
                  value,
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: AppFonts.familyFor(value),
                  ),
                ),
                onPressed: () => onPick(value),
              ),
            )
                .toList(),
          ),
          const SizedBox(height: 22),
        ],
        if (app.categories.isNotEmpty) ...[
          Text(
            t.categories,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: app.categories
                .map(
                  (category) => ActionChip(
                label: Text(
                  app.text(category.name),
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: AppFonts.familyFor(app.text(category.name)),
                  ),
                ),
                onPressed: () => onPick(app.text(category.name)),
              ),
            )
                .toList(),
          ),
          const SizedBox(height: 22),
        ],
        Text(
          t.popular,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        ...app.popularSermons(limit: 5).map(
              (sermon) => SermonTile(
            sermon: sermon,
            dense: true,
            showDate: false,
            onTap: () => onPick(app.text(sermon.title)),
          ),
        ),
      ],
    );
  }
}
