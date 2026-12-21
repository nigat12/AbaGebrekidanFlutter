import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/sermon.dart';
import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import 'cover_image.dart';

/// Persistent mini player docked cleanly above the bottom bar.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.onOpen, this.onClose});

  final VoidCallback onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final playback = context.watch<PlaybackController>();
    final sermon = playback.sermon;
    if (sermon == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final t = app.strings;
    final title = app.text(sermon.title);
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F2E) : const Color(0xFF23272F),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.20),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 42,
                      height: 42,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CoverImage(
                            path: app.asset(sermon.thumbnail),
                            borderRadius: BorderRadius.circular(9),
                            cacheHeight: 120,
                            fallbackSeed: sermon.id.hashCode,
                          ),
                          if (playback.isPreparing)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Center(
                                child: SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: Colors.white,
                                  ),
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
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppFonts.familyFor(title),
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                playback.kind == MediaKind.video
                                    ? Icons.videocam_rounded
                                    : Icons.graphic_eq_rounded,
                                size: 10,
                                color: AppColors.gold.withValues(alpha: 0.9),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${Fmt.clock(playback.position)} / ${Fmt.clock(playback.duration)}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2,
                                  color: Colors.white.withValues(alpha: 0.62),
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              if (playback.sleepRemaining != null) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.bedtime_rounded,
                                  size: 10,
                                  color: AppColors.gold.withValues(alpha: 0.9),
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  Fmt.clock(playback.sleepRemaining!),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.gold.withValues(alpha: 0.9),
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    _MiniButton(
                      icon: Icons.replay_10_rounded,
                      onPressed: () => playback.skipRelative(-10),
                      tooltip: t.skipBack,
                    ),
                    const SizedBox(width: 2),
                    _PlayPauseButton(playback: playback),
                    const SizedBox(width: 2),
                    _MiniButton(
                      icon: Icons.forward_30_rounded,
                      onPressed: () => playback.skipRelative(30),
                      tooltip: t.skipForward,
                    ),
                    if (onClose != null) ...[
                      const SizedBox(width: 2),
                      _MiniButton(
                        icon: Icons.close_rounded,
                        onPressed: onClose!,
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 7),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: playback.progressFraction,
                    minHeight: 2.4,
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    valueColor: const AlwaysStoppedAnimation(AppColors.gold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({required this.playback});

  final PlaybackController playback;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => playback.toggle(),
      child: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: AppColors.gold,
          shape: BoxShape.circle,
        ),
        child: Icon(
          playback.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          size: 23,
          color: const Color(0xFF22170A),
        ),
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({required this.icon, required this.onPressed, this.tooltip});

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      iconSize: 19,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      color: Colors.white.withValues(alpha: 0.85),
      icon: Icon(icon),
    );
  }
}
