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
import '../widgets/cover_image.dart';
import '../widgets/sermon_cards.dart';
import 'player_screen.dart';

/// Sermon detail: artwork hero, format availability, rewarded download options,
/// series context and "more like this".
class SermonDetailScreen extends StatelessWidget {
  const SermonDetailScreen({super.key, required this.sermon});

  final Sermon sermon;

  static bool _canDownloadAny(Sermon s) {
    final canAudio = s.audio != null && s.audio!.canDownloadFromServer;
    final canVideo = s.video != null && s.video!.canDownloadFromServer;
    return canAudio || canVideo;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);
    final title = app.text(sermon.title);
    final speakerName = app.text(sermon.speaker);
    final descriptionText = app.text(sermon.description);
    final series = app.seriesById(sermon.seriesId);
    final progress = app.progressFor(sermon.id);
    final seriesItems =
    app.sermonsInSeries(sermon.seriesId).where((s) => s.id != sermon.id).take(4).toList();
    final related = app.recommendations(seedId: sermon.id, limit: 8);
    final isFav = app.isFavourite(sermon.id);
    final canDownload = _canDownloadAny(sermon);

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            backgroundColor: theme.colorScheme.surface,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: _CircleButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: _CircleButton(
                  icon: isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: isFav ? AppColors.madder : null,
                  onTap: () {
                    final added = app.toggleFavourite(sermon.id);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(added ? t.savedToFavourites : t.removedFromFavourites),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                  },
                ),
              ),
              const SizedBox(width: 4),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  CoverImage(
                    path: app.asset(sermon.thumbnail),
                    borderRadius: BorderRadius.zero,
                    fallbackSeed: sermon.id.hashCode,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.55, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.42),
                          Colors.black.withValues(alpha: 0.12),
                          theme.colorScheme.surface,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 14,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        MediaBadge(sermon: sermon),
                        if (sermon.flags.isNew)
                          StatusPill(label: t.newBadge, color: AppColors.madder),
                        if (app.isDownloadedPartly(sermon.id))
                          StatusPill(
                            label: t.offlineBadge,
                            color: AppColors.offlineBadge,
                            icon: Icons.download_done_rounded,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: pagePadding(context).copyWith(top: 10),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFamily: AppFonts.familyFor(title),
                    fontWeight: FontWeight.w800,
                    height: 1.24,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        speakerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11.4,
                          fontWeight: FontWeight.w600,
                          fontFamily: AppFonts.familyFor(speakerName),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.visibility_outlined,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      Fmt.count(sermon.stats.playCount),
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.4),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _PrimaryActions(
                  sermon: sermon,
                  progress: progress,
                  canDownload: canDownload,
                  onPlay: () => _play(context, app, sermon),
                  onResume: () => _play(context, app, sermon),
                  onDownload: () => _showDownloadSheet(context, sermon),
                ),
                if (progress != null && progress.isMeaningful) ...[
                  const SizedBox(height: 12),
                  _ProgressCard(sermon: sermon, progressSeconds: progress.positionSeconds),
                ],
                const SizedBox(height: 20),
                _InfoRow(
                  items: [
                    (Icons.timer_outlined, t.duration, Fmt.duration(sermon.durationSeconds, t)),
                    (
                    Icons.calendar_today_outlined,
                    t.publishedOn,
                    Fmt.fullDate(sermon.publishedAt, t),
                    ),
                    (
                    Icons.collections_bookmark_outlined,
                    t.series,
                    series != null ? app.text(series.name) : speakerName,
                    ),
                  ],
                ),
                if (descriptionText.trim().isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    t.aboutSermon,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    descriptionText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.7,
                      fontFamily: AppFonts.familyFor(descriptionText),
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (sermon.tags(app.language.code).isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: sermon
                        .tags(app.language.code)
                        .map(
                          (tag) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '#$tag',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            fontFamily: AppFonts.familyFor(tag),
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 14),
                NativeAdSermonRow(
                  key: ValueKey('detail_native_ad_${sermon.id}'),
                  slotIndex: 0,
                ),
                if (series != null && seriesItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text(
                        t.inThisSeries,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          app.text(series.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            fontFamily: AppFonts.familyFor(app.text(series.name)),
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...seriesItems.map(
                        (s) => SermonTile(
                      sermon: s,
                      dense: true,
                      showSeries: false,
                      onTap: () => _openSermon(context, s),
                    ),
                  ),
                ],
                if (related.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  SectionHeader(title: t.youMightAlsoLike, icon: Icons.auto_awesome_rounded),
                  SizedBox(
                    height: 172,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: related.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 11),
                      itemBuilder: (context, index) => RailCard(
                        sermon: related[index],
                        width: MediaQuery.sizeOf(context).width > 600 ? 230 : 196,
                        onTap: () => _openSermon(context, related[index]),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 30),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _openSermon(BuildContext context, Sermon target) async {
    await context.read<AdService>().recordSermonInteraction(context);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SermonDetailScreen(sermon: target),
      ),
    );
  }

  static Future<void> _play(BuildContext context, AppState app, Sermon sermon) async {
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
            siblingQueue: app.sermonsInSeries(sermon.seriesId),
          ),
        ),
      );
    }
  }

  static void _showDownloadSheet(BuildContext context, Sermon sermon) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => _DownloadSheet(sermon: sermon),
    );
  }
}

class _PrimaryActions extends StatelessWidget {
  const _PrimaryActions({
    required this.sermon,
    required this.progress,
    required this.canDownload,
    required this.onPlay,
    required this.onResume,
    required this.onDownload,
  });

  final Sermon sermon;
  final PlaybackProgress? progress;
  final bool canDownload;
  final VoidCallback onPlay;
  final VoidCallback onResume;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final canResume = progress != null && progress!.isMeaningful;
    final downloaded = app.isDownloadedPartly(sermon.id);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: canResume ? onResume : onPlay,
                  icon: Icon(
                    canResume ? Icons.play_circle_outline_rounded : Icons.play_arrow_rounded,
                    size: 22,
                  ),
                  label: Text(
                    canResume
                        ? '${t.resume} · ${Fmt.clockFromSeconds(progress!.positionSeconds)}'
                        : t.play,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      height: 1.1,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: const Color(0xFF22170A),
                    minimumSize: const Size.fromHeight(50),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
              ),
            ),
            if (canDownload || downloaded) ...[
              const SizedBox(width: 10),
              SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: onDownload,
                  icon: Icon(
                    downloaded ? Icons.download_done_rounded : Icons.download_rounded,
                    size: 19,
                  ),
                  label: Text(
                    downloaded ? t.downloaded : t.download,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      height: 1.1,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(110, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    foregroundColor: downloaded ? AppColors.offlineBadge : null,
                    side: BorderSide(
                      color: downloaded
                          ? AppColors.offlineBadge.withValues(alpha: 0.5)
                          : Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (sermon.hasVideo && sermon.hasAudio)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    app.isAmharic
                        ? 'ይህ ስብከት በቪዲዮና በድምፅ ይገኛል — በማጫወቻው ውስጥ መቀያየር ይችላሉ።'
                        : 'This sermon is available in both video and audio — switch inside the player.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 10.6,
                      fontFamily: app.isAmharic ? AppFonts.ethiopic : AppFonts.latin,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.sermon, required this.progressSeconds});

  final Sermon sermon;
  final int progressSeconds;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final fraction =
    sermon.durationSeconds == 0 ? 0.0 : progressSeconds / sermon.durationSeconds;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, size: 14, color: theme.colorScheme.primary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  app.strings.continueListening,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(fontSize: 10.5),
                ),
              ),
              Text(
                '${Fmt.clockFromSeconds(progressSeconds)} / ${Fmt.clockFromSeconds(sermon.durationSeconds)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ThinProgress(value: fraction, height: 3.5),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.items});

  final List<(IconData, String, String)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
      ),
      child: Row(
        children: items
            .map(
              (item) => Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  Icon(item.$1, size: 15, color: theme.colorScheme.primary),
                  const SizedBox(height: 5),
                  Text(
                    item.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 8.8,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 10.6,
                      fontFamily: AppFonts.familyFor(item.$3),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
            .toList(),
      ),
    );
  }
}

class _DownloadSheet extends StatelessWidget {
  const _DownloadSheet({required this.sermon});

  final Sermon sermon;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);

    final canDownloadAudio =
        sermon.audio != null && sermon.audio!.canDownloadFromServer;
    final canDownloadVideo =
        sermon.video != null && sermon.video!.canDownloadFromServer;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.downloadOptions,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              t.downloadsEmptyHint,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
            const SizedBox(height: 16),
            if (canDownloadAudio)
              _DownloadRow(
                sermon: sermon,
                kind: MediaKind.audio,
                track: sermon.audio!,
              ),
            if (canDownloadAudio && canDownloadVideo) const SizedBox(height: 10),
            if (canDownloadVideo)
              _DownloadRow(
                sermon: sermon,
                kind: MediaKind.video,
                track: sermon.video!,
              ),
          ],
        ),
      ),
    );
  }
}

class _DownloadRow extends StatelessWidget {
  const _DownloadRow({
    required this.sermon,
    required this.kind,
    required this.track,
  });

  final Sermon sermon;
  final MediaKind kind;
  final MediaTrack track;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);

    final record = app.downloadFor(sermon.id, kind);
    final job = app.jobFor(sermon.id, kind);
    final isVideo = kind == MediaKind.video;

    final subtitleParts = <String>[
      if (track.durationSeconds > 0) Fmt.duration(track.durationSeconds, t),
      if (track.sizeBytes > 0) Fmt.bytes(track.sizeBytes),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              TintedIcon(
                icon: isVideo ? Icons.videocam_rounded : Icons.graphic_eq_rounded,
                color: isVideo ? AppColors.videoBadge : AppColors.audioBadge,
                size: 38,
                iconSize: 18,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isVideo ? t.downloadVideo : t.downloadAudio,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFamily:
                        AppFonts.familyFor(isVideo ? t.downloadVideo : t.downloadAudio),
                      ),
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitleParts.join(' · '),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 9.8,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (job != null && !job.isFinished)
                SizedBox(
                  width: 34,
                  height: 34,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: job.fraction,
                        strokeWidth: 2.6,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      ),
                      Text(
                        '${job.percent}',
                        style: const TextStyle(fontSize: 8.6, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                )
              else if (record != null)
                IconButton(
                  onPressed: () => app.removeDownload(sermon.id, kind),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                )
              else
                FilledButton.tonal(
                  onPressed: () async {
                    final unlocked = await context.read<AdService>().requestRewardedDownload(
                      context,
                      sermon: sermon,
                    );
                    if (unlocked && context.mounted) {
                      app.startDownload(sermon, kind);
                    }
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(84, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: Text(t.download, style: const TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          if (job != null && !job.isFinished) ...[
            const SizedBox(height: 9),
            ThinProgress(value: job.fraction, height: 3),
          ],
          if (record != null)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 12,
                    color: AppColors.offlineBadge,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    t.downloaded,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 9.6,
                      color: AppColors.offlineBadge,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap, this.color});

  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.34),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Icon(icon, size: 19, color: color ?? Colors.white),
      ),
    );
  }
}
