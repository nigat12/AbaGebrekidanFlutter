import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../components.dart';
import '../format.dart';
import '../widgets/cover_image.dart';
import 'detail_screen.dart';
import 'player_screen.dart';

/// Saved (offline) tab: downloads grouped by sermon with live progress,
/// per-track management and total storage used.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);
    final sermons = app.downloadedSermons;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.downloads, style: TextStyle(fontFamily: AppFonts.familyFor(t.downloads))),
        actions: [
          if (sermons.isNotEmpty)
            IconButton(
              tooltip: t.clearAllDownloads,
              onPressed: () => _confirmClearAll(context, app),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: sermons.isEmpty
          ? EmptyState(
              icon: Icons.download_for_offline_outlined,
              title: t.downloadsEmpty,
              message: t.downloadsEmptyHint,
            )
          : ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.sd_storage_outlined, size: 17, color: theme.colorScheme.primary),
                      const SizedBox(width: 9),
                      Text(
                        t.totalStorage,
                        style: theme.textTheme.labelMedium?.copyWith(fontSize: 11),
                      ),
                      const Spacer(),
                      Text(
                        Fmt.bytes(app.totalDownloadBytes),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...sermons.map((sermon) => _DownloadCard(sermon: sermon)),
              ],
            ),
    );
  }

  Future<void> _confirmClearAll(BuildContext context, AppState app) async {
    final t = app.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.clearAllDownloads),
        content: Text(t.removeDownloadConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(t.delete)),
        ],
      ),
    );
    if (ok == true) await app.removeAllDownloads();
  }
}

class _DownloadCard extends StatelessWidget {
  const _DownloadCard({required this.sermon});

  final Sermon sermon;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);
    final title = app.text(sermon.title);
    final audio = app.downloadFor(sermon.id, MediaKind.audio);
    final video = app.downloadFor(sermon.id, MediaKind.video);
    final bytes = (audio?.bytes ?? 0) + (video?.bytes ?? 0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 108,
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: CoverImage(
                      path: app.asset(sermon.thumbnail),
                      cacheHeight: 160,
                      borderRadius: BorderRadius.circular(10),
                      fallbackSeed: sermon.id.hashCode,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFamily: AppFonts.familyFor(title),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(Icons.download_done_rounded, size: 11, color: AppColors.offlineBadge),
                          const SizedBox(width: 3),
                          Text(
                            Fmt.bytes(bytes),
                            style: theme.textTheme.labelSmall?.copyWith(fontSize: 9.6),
                          ),
                          const SizedBox(width: 8),
                          if (video != null) _TrackPill(label: t.videoBadge, color: AppColors.videoBadge),
                          if (audio != null) ...[
                            const SizedBox(width: 4),
                            _TrackPill(label: t.audioBadge, color: AppColors.audioBadge),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _play(context, app, sermon),
                  icon: Icon(Icons.play_circle_fill_rounded, size: 30, color: theme.colorScheme.primary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => SermonDetailScreen(sermon: sermon)),
                    ),
                    icon: const Icon(Icons.info_outline_rounded, size: 15),
                    label: Text(t.aboutSermon, style: const TextStyle(fontSize: 11)),
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    if (video != null) app.removeDownload(sermon.id, MediaKind.video);
                    if (audio != null) app.removeDownload(sermon.id, MediaKind.audio);
                  },
                  icon: Icon(Icons.delete_outline_rounded, size: 15, color: theme.colorScheme.error),
                  label: Text(
                    t.delete,
                    style: TextStyle(fontSize: 11, color: theme.colorScheme.error),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _play(BuildContext context, AppState app, Sermon sermon) async {
    final playback = context.read<PlaybackController>();
    MediaKind kind = MediaKind.audio;
    if (app.downloadFor(sermon.id, MediaKind.video) != null) kind = MediaKind.video;
    app.recordListen(sermon.id);
    await playback.open(sermon, preferredKind: kind, autoplay: true);
    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerScreen(sermon: sermon, initialKind: playback.kind),
        ),
      );
    }
  }
}

class _TrackPill extends StatelessWidget {
  const _TrackPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 7.6,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
          color: color,
          height: 1.2,
          fontFamily: AppFonts.familyFor(label),
        ),
      ),
    );
  }
}
