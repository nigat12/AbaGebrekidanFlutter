import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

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

/// Full-screen player with official YouTube IFrame / native video / audio
/// surface, custom transport controls, and recommendations.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.sermon,
    this.initialKind,
    this.siblingQueue = const [],
  });

  final Sermon sermon;
  final MediaKind? initialKind;
  final List<Sermon> siblingQueue;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late Sermon _sermon;
  bool _showResumeBanner = false;

  /// Recommendations are computed once per sermon instead of on every rebuild
  /// (AppState notifies frequently while progress is being saved).
  List<Sermon>? _recommendedCache;
  Object? _recommendedCacheFor;

  @override
  void initState() {
    super.initState();
    _sermon = widget.sermon;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final playback = context.read<PlaybackController>();
    final app = context.read<AppState>();
    await playback.open(_sermon, preferredKind: widget.initialKind, autoplay: true);
    app.recordListen(_sermon.id);
    if (mounted && playback.resumeTarget != null) {
      setState(() => _showResumeBanner = true);
      Future<void>.delayed(const Duration(seconds: 6), () {
        if (mounted) setState(() => _showResumeBanner = false);
      });
    }
  }

  Future<void> _switchSermon(Sermon next) async {
    await context.read<AdService>().recordSermonInteraction(context);
    if (!mounted) return;
    final playback = context.read<PlaybackController>();
    final app = context.read<AppState>();
    setState(() {
      _sermon = next;
      _showResumeBanner = false;
    });
    await playback.open(next, preferredKind: app.preferredKind(next), autoplay: true);
    if (mounted) app.recordListen(next.id);
  }

  Future<void> _playSibling(int delta) async {
    final app = context.read<AppState>();
    final queue = widget.siblingQueue.isEmpty
        ? app.sermonsInSeries(_sermon.seriesId)
        : widget.siblingQueue;
    if (queue.isEmpty) return;
    final index = queue.indexWhere((s) => s.id == _sermon.id);
    if (index == -1) return;
    final target = index + delta;
    if (target < 0 || target >= queue.length) return;
    await _switchSermon(queue[target]);
  }

  List<Sermon> _recommendationsFor(AppState app) {
    final cached = _recommendedCache;
    if (cached != null && cached.isNotEmpty && _recommendedCacheFor == _sermon.id) {
      return cached;
    }
    final fresh = app.recommendations(seedId: _sermon.id, limit: 8).toList();
    _recommendedCache = fresh;
    _recommendedCacheFor = _sermon.id;
    return fresh;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final playback = context.watch<PlaybackController>();
    final t = app.strings;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isVideo = playback.kind == MediaKind.video && _sermon.hasVideo;
    final title = app.text(_sermon.title);

    final queue = widget.siblingQueue.isEmpty
        ? app.sermonsInSeries(_sermon.seriesId)
        : widget.siblingQueue;
    final queueIndex = queue.indexWhere((s) => s.id == _sermon.id);
    final hasPrevious = queueIndex > 0;
    final hasNext = queueIndex >= 0 && queueIndex < queue.length - 1;
    final recommended = _recommendationsFor(app);
    final moreInSeries = queue.where((s) => s.id != _sermon.id).take(4).toList();

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF080B12) : theme.colorScheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _PlayerTopBar(
              title: title,
              subtitle: app.text(_sermon.speaker),
              onClose: () => Navigator.of(context).maybePop(),
              onMore: () => _showPlayerSheet(context, app, playback),
            ),
            if (isVideo)
              RepaintBoundary(
                child: _VideoSurface(playback: playback),
              )
            else
              _AudioSurface(sermon: _sermon),
            if (_showResumeBanner && playback.resumeTarget != null)
              _ResumeBanner(
                position: playback.resumeTarget!,
                strings: t,
                onStartOver: () {
                  playback.startOver();
                  setState(() => _showResumeBanner = false);
                },
                onDismiss: () => setState(() => _showResumeBanner = false),
              ),
            if (playback.error != null)
              _ErrorBanner(
                message: t.playbackError,
                hint: t.playbackErrorHint,
                onRetry: _start,
              ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 36),
                children: [
                  RepaintBoundary(
                    child: _Scrubber(playback: playback),
                  ),
                  const SizedBox(height: 6),
                  _TransportRow(
                    playback: playback,
                    hasPrevious: hasPrevious,
                    hasNext: hasNext,
                    onPrevious: () => _playSibling(-1),
                    onNext: () => _playSibling(1),
                  ),
                  const SizedBox(height: 14),
                  _QuickActions(
                    sermon: _sermon,
                    playback: playback,
                    showFormatSwitch: _sermon.hasVideo && _sermon.hasAudio,
                    onShowSheet: () => _showPlayerSheet(context, app, playback),
                  ),
                  const SizedBox(height: 20),
                  _TitleBlock(sermon: _sermon),
                  if (hasNext) ...[
                    const SizedBox(height: 22),
                    _UpNext(
                      sermon: queue[queueIndex + 1],
                      onTap: () => _playSibling(1),
                    ),
                  ],
                  if (moreInSeries.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    SectionHeader(
                      title: t.moreInSeries,
                      icon: Icons.queue_music_rounded,
                    ),
                    for (final item in moreInSeries)
                      SermonTile(
                        sermon: item,
                        dense: true,
                        showSeries: false,
                        onTap: () => _switchSermon(item),
                        trailing: IconButton(
                          onPressed: () => _switchSermon(item),
                          icon: Icon(
                            Icons.play_circle_fill_rounded,
                            size: 26,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                  ],
                  if (recommended.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    SectionHeader(
                      title: t.recommendedForYou,
                      subtitle: t.becauseYouListened,
                      icon: Icons.auto_awesome_rounded,
                    ),
                    NativeAdSermonRow(
                      key: ValueKey('player_native_ad_${_sermon.id}'),
                      slotIndex: 0,
                    ),
                    for (final rec in recommended)
                      SermonTile(
                        sermon: rec,
                        dense: true,
                        onTap: () => _switchSermon(rec),
                        trailing: IconButton(
                          onPressed: () => _switchSermon(rec),
                          icon: Icon(
                            Icons.play_circle_outline_rounded,
                            size: 26,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPlayerSheet(BuildContext context, AppState app, PlaybackController playback) {
    final t = app.strings;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.playback,
                  style: Theme.of(sheetContext)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                Text(t.speed, style: Theme.of(sheetContext).textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((value) {
                    final selected = (playback.speed - value).abs() < 0.01;
                    return ChoiceChip(
                      label: Text('${value == value.roundToDouble() ? value.toInt() : value}x'),
                      selected: selected,
                      onSelected: (_) {
                        playback.setSpeed(value);
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                Text(t.sleepTimer, style: Theme.of(sheetContext).textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SleepChip(
                      label: t.sleepTimerOff,
                      selected: playback.sleepRemaining == null && !playback.sleepAtEnd,
                      onTap: () {
                        playback.setSleepTimer(null);
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                    for (final minutes in [5, 10, 15, 30, 45])
                      _SleepChip(
                        label: '$minutes ${t.minutesShort}',
                        selected: playback.sleepRemaining != null &&
                            playback.sleepRemaining!.inMinutes <= minutes,
                        onTap: () {
                          playback.setSleepTimer(Duration(minutes: minutes));
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                    _SleepChip(
                      label: t.sleepEnd,
                      selected: playback.sleepAtEnd,
                      onTap: () {
                        playback.setSleepTimer(null, atEndOfSermon: true);
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                  ],
                ),
                if (_sermon.hasVideo && _sermon.hasAudio) ...[
                  const SizedBox(height: 20),
                  Text(t.mediaFormat, style: Theme.of(sheetContext).textTheme.labelMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<MediaKind>(
                    segments: [
                      ButtonSegment(
                        value: MediaKind.video,
                        icon: const Icon(Icons.videocam_rounded, size: 16),
                        label: Text(t.filterVideo),
                      ),
                      ButtonSegment(
                        value: MediaKind.audio,
                        icon: const Icon(Icons.graphic_eq_rounded, size: 16),
                        label: Text(t.filterAudio),
                      ),
                    ],
                    selected: {playback.kind ?? MediaKind.audio},
                    onSelectionChanged: (value) {
                      playback.switchKind(value.first);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.done_all_rounded),
                  title: Text(t.markFinished),
                  onTap: () {
                    app.markCompleted(_sermon.id, playback.kind ?? MediaKind.audio);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlayerTopBar extends StatelessWidget {
  const _PlayerTopBar({
    required this.title,
    required this.subtitle,
    required this.onClose,
    required this.onMore,
  });

  final String title;
  final String subtitle;
  final VoidCallback onClose;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: AppFonts.familyFor(title),
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10.4,
                    fontFamily: AppFonts.familyFor(subtitle),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onMore,
            icon: const Icon(Icons.more_horiz_rounded, size: 22),
          ),
        ],
      ),
    );
  }
}

/// Renders either the Official YouTube IFrame Player or native `VideoPlayer`.
class _VideoSurface extends StatefulWidget {
  const _VideoSurface({
    required this.playback,
  });

  final PlaybackController playback;

  @override
  State<_VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<_VideoSurface> {
  IconData? _transientIcon;
  String? _transientLabel;
  Timer? _feedbackTimer;

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    super.dispose();
  }

  void _showTransientFeedback(IconData icon, {String? label}) {
    _feedbackTimer?.cancel();
    setState(() {
      _transientIcon = icon;
      _transientLabel = label;
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _transientIcon = null;
          _transientLabel = null;
        });
      }
    });
  }

  void _handleSingleTap() {
    final willPlay = !widget.playback.isPlaying;
    widget.playback.toggle();
    _showTransientFeedback(
      willPlay ? Icons.play_arrow_rounded : Icons.pause_rounded,
    );
  }

  void _handleDoubleTapDown(TapDownDetails details, double width) {
    final dx = details.localPosition.dx;
    if (dx < width / 3) {
      widget.playback.skipRelative(-10);
      _showTransientFeedback(Icons.replay_10_rounded, label: '-10s');
    } else if (dx > (width * 2) / 3) {
      widget.playback.skipRelative(30);
      _showTransientFeedback(Icons.forward_30_rounded, label: '+30s');
    } else {
      _handleSingleTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    final playback = widget.playback;
    final ytController = playback.youtubeController;
    final videoController = playback.videoController;
    final isYoutube = ytController != null;
    final ready = isYoutube || (videoController != null && videoController.value.isInitialized);

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              fit: StackFit.expand,
              children: [
                if (isYoutube)
                  YoutubePlayer(
                    key: ValueKey('yt_${ytController.initialVideoId}'),
                    controller: ytController,
                    aspectRatio: 16 / 9,
                    showVideoProgressIndicator: false,
                    onReady: () {
                      debugPrint(
                        '[PlayerScreen] YouTube IFrame onReady fired for '
                            'videoId="${ytController.initialVideoId}"',
                      );
                    },
                    onEnded: (_) {
                      debugPrint('[PlayerScreen] YouTube video ended.');
                    },
                  )
                else if (ready && videoController != null)
                  Center(
                    child: AspectRatio(
                      aspectRatio: videoController.value.aspectRatio == 0
                          ? 16 / 9
                          : videoController.value.aspectRatio,
                      child: VideoPlayer(videoController),
                    ),
                  )
                else
                  const Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white70),
                    ),
                  ),
                if (ready && playback.isBuffering)
                  const IgnorePointer(
                    child: Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                if (ready)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _handleSingleTap,
                    onDoubleTapDown: (details) =>
                        _handleDoubleTapDown(details, constraints.maxWidth),
                    onDoubleTap: () {},
                    child: const SizedBox.expand(),
                  ),
                IgnorePointer(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      opacity: _transientIcon != null ? 1.0 : 0.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.60),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_transientIcon != null)
                              Icon(_transientIcon, color: Colors.white, size: 30),
                            if (_transientLabel != null) ...[
                              const SizedBox(width: 6),
                              Text(
                                _transientLabel!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AudioSurface extends StatelessWidget {
  const _AudioSurface({required this.sermon});

  final Sermon sermon;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 4),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240, maxHeight: 240),
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.18),
                    blurRadius: 36,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: CoverImage(
                path: app.asset(sermon.thumbnail),
                borderRadius: BorderRadius.circular(24),
                cacheHeight: 500,
                fallbackSeed: sermon.id.hashCode,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResumeBanner extends StatelessWidget {
  const _ResumeBanner({
    required this.position,
    required this.strings,
    required this.onStartOver,
    required this.onDismiss,
  });

  final Duration position;
  final dynamic strings;
  final VoidCallback onStartOver;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.history_rounded, size: 18, color: theme.colorScheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${strings.resumeFrom} ${Fmt.clock(position)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
            ),
            TextButton(
              onPressed: onStartOver,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onPrimaryContainer,
              ),
              child: Text(
                '${strings.startOver}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: onDismiss,
              iconSize: 15,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.close_rounded, color: theme.colorScheme.onPrimaryContainer),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.hint, required this.onRetry});

  final String message;
  final String hint;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, size: 18, color: theme.colorScheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                  Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 10.5,
                      color: theme.colorScheme.onErrorContainer.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onErrorContainer),
              child: const Icon(Icons.refresh_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class _Scrubber extends StatefulWidget {
  const _Scrubber({required this.playback});

  final PlaybackController playback;

  @override
  State<_Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<_Scrubber> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final playback = widget.playback;

    return ValueListenableBuilder<Duration>(
      valueListenable: playback.durationListenable,
      builder: (context, duration, _) {
        final totalMs = duration.inMilliseconds;
        return ValueListenableBuilder<Duration>(
          valueListenable: playback.positionListenable,
          builder: (context, currentPosition, _) {
            final liveFraction = totalMs <= 0
                ? 0.0
                : (currentPosition.inMilliseconds / totalMs).clamp(0.0, 1.0);
            final value = (_dragValue ?? liveFraction).clamp(0.0, 1.0);
            final displayPosition = _dragValue == null
                ? currentPosition
                : Duration(milliseconds: (totalMs * _dragValue!).round());

            return Column(
              children: [
                SizedBox(
                  height: 26,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.center,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: value,
                              minHeight: 4,
                              backgroundColor: theme.colorScheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation(theme.colorScheme.primary),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: Colors.transparent,
                            inactiveTrackColor: Colors.transparent,
                            thumbColor: theme.colorScheme.primary,
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                          ),
                          child: Slider(
                            value: value,
                            onChangeStart: (v) => setState(() => _dragValue = v),
                            onChanged: (v) => setState(() => _dragValue = v),
                            onChangeEnd: (v) {
                              final millis = (totalMs * v).round();
                              setState(() => _dragValue = null);
                              playback.seek(Duration(milliseconds: millis));
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        Fmt.clock(displayPosition),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        Fmt.clock(duration),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TransportRow extends StatelessWidget {
  const _TransportRow({
    required this.playback,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
  });

  final PlaybackController playback;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = playback.isPreparing || playback.isBuffering;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          onPressed: hasPrevious ? onPrevious : null,
          iconSize: 26,
          icon: const Icon(Icons.skip_previous_rounded),
          color: theme.colorScheme.onSurface,
        ),
        IconButton(
          onPressed: () => playback.skipRelative(-10),
          iconSize: 30,
          icon: const Icon(Icons.replay_10_rounded),
          color: theme.colorScheme.onSurface,
        ),
        GestureDetector(
          onTap: () => playback.toggle(),
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.goldGradient,
              boxShadow: [
                BoxShadow(
                  color: AppColors.gold.withValues(alpha: 0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: busy
                ? const Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: Color(0xFF22170A),
              ),
            )
                : Icon(
              playback.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 38,
              color: const Color(0xFF22170A),
            ),
          ),
        ),
        IconButton(
          onPressed: () => playback.skipRelative(30),
          iconSize: 30,
          icon: const Icon(Icons.forward_30_rounded),
          color: theme.colorScheme.onSurface,
        ),
        IconButton(
          onPressed: hasNext ? onNext : null,
          iconSize: 26,
          icon: const Icon(Icons.skip_next_rounded),
          color: theme.colorScheme.onSurface,
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.sermon,
    required this.playback,
    required this.showFormatSwitch,
    required this.onShowSheet,
  });

  final Sermon sermon;
  final PlaybackController playback;
  final bool showFormatSwitch;
  final VoidCallback onShowSheet;

  static MediaKind? _resolvableDownloadKind(AppState app, Sermon sermon) {
    final suggested = app.suggestedDownloadKind(sermon);
    final primaryTrack = suggested == MediaKind.video ? sermon.video : sermon.audio;
    if (primaryTrack != null && primaryTrack.canDownloadFromServer) {
      return suggested;
    }
    if (sermon.audio != null && sermon.audio!.canDownloadFromServer) {
      return MediaKind.audio;
    }
    if (sermon.video != null && sermon.video!.canDownloadFromServer) {
      return MediaKind.video;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final t = app.strings;
    final theme = Theme.of(context);
    final isFav = app.isFavourite(sermon.id);
    final downloaded = app.isDownloadedPartly(sermon.id);
    final downloadableKind = _resolvableDownloadKind(app, sermon);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _ActionChip(
          icon: isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: t.favourite,
          active: isFav,
          activeColor: AppColors.madder,
          onTap: () {
            final added = app.toggleFavourite(sermon.id);
            _toast(context, added ? t.savedToFavourites : t.removedFromFavourites);
          },
        ),
        if (downloadableKind != null || downloaded)
          _ActionChip(
            icon: downloaded ? Icons.download_done_rounded : Icons.download_rounded,
            label: downloaded ? t.downloaded : t.download,
            active: downloaded,
            activeColor: AppColors.offlineBadge,
            onTap: () => _handleDownload(context, app, sermon, downloadableKind),
          ),
        _ActionChip(
          icon: Icons.speed_rounded,
          label:
          '${playback.speed == playback.speed.roundToDouble() ? playback.speed.toInt() : playback.speed}x',
          onTap: onShowSheet,
        ),
        if (showFormatSwitch)
          _ActionChip(
            icon: playback.kind == MediaKind.video
                ? Icons.graphic_eq_rounded
                : Icons.videocam_rounded,
            label: playback.kind == MediaKind.video
                ? (app.isAmharic ? 'ድምፅ' : 'Audio')
                : (app.isAmharic ? 'ቪዲዮ' : 'Video'),
            onTap: () => playback.switchKind(
              playback.kind == MediaKind.video ? MediaKind.audio : MediaKind.video,
            ),
          )
        else
          _ActionChip(
            icon: Icons.bedtime_outlined,
            label: t.sleepTimer,
            active: playback.sleepRemaining != null || playback.sleepAtEnd,
            activeColor: theme.colorScheme.primary,
            onTap: onShowSheet,
          ),
      ],
    );
  }

  Future<void> _handleDownload(
      BuildContext context,
      AppState app,
      Sermon sermon,
      MediaKind? downloadableKind,
      ) async {
    final t = app.strings;
    if (app.isDownloadedPartly(sermon.id)) {
      _toast(context, t.alreadyDownloaded);
      return;
    }
    if (downloadableKind == null) return;

    final unlocked = await context.read<AdService>().requestRewardedDownload(
      context,
      sermon: sermon,
    );
    if (!unlocked || !context.mounted) return;
    app.startDownload(sermon, downloadableKind);
    _toast(context, t.downloading);
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.activeColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
    active ? (activeColor ?? theme.colorScheme.primary) : theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9.6,
                color: color,
                fontFamily: AppFonts.familyFor(label),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.sermon});

  final Sermon sermon;

  bool _hasMeaningfulDescription(String title, String description) {
    String normalize(String input) {
      return input
          .replaceAll(RegExp(r'[\s\|\-\\\_\.\,\!\?\:\;]+'), ' ')
          .trim()
          .toLowerCase();
    }

    final normDesc = normalize(description);
    if (normDesc.isEmpty) return false;
    final normTitle = normalize(title);
    if (normDesc == normTitle) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = app.strings;
    final title = app.text(sermon.title);
    final description = app.text(sermon.description);
    final series = app.seriesById(sermon.seriesId);
    final showDescription = _hasMeaningfulDescription(title, description);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (series != null) ...[
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    app.text(series.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontSize: 9.6,
                      letterSpacing: 0.3,
                      fontFamily: AppFonts.familyFor(app.text(series.name)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              '${Fmt.count(sermon.stats.playCount)} ${t.plays}',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
            ),
            const Spacer(),
            Text(
              Fmt.fullDate(sermon.publishedAt, t),
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontFamily: AppFonts.familyFor(title),
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        if (showDescription) ...[
          const SizedBox(height: 10),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.65,
              fontFamily: AppFonts.familyFor(description),
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _UpNext extends StatelessWidget {
  const _UpNext({required this.sermon, required this.onTap});

  final Sermon sermon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final t = app.strings;
    final title = app.text(sermon.title);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: CoverImage(
                  path: app.asset(sermon.thumbnail),
                  cacheHeight: 160,
                  borderRadius: BorderRadius.circular(8),
                  fallbackSeed: sermon.id.hashCode,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.upNext.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 8.6,
                      letterSpacing: 0.8,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFamily: AppFonts.familyFor(title),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.4,
                      height: 1.28,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.play_circle_fill_rounded, color: theme.colorScheme.primary, size: 26),
          ],
        ),
      ),
    );
  }
}

class _SleepChip extends StatelessWidget {
  const _SleepChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}
