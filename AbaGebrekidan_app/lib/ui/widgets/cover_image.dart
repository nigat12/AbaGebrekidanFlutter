import 'package:flutter/material.dart';

import '../format.dart';
import '../../theme/app_theme.dart';

/// Renders a sermon thumbnail from a local asset (bundled sample) or a remote
/// URL (your real API), with a branded fallback so a missing image never shows
/// a broken box.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.cacheHeight,
    this.borderRadius,
    this.fallbackSeed = 0,
  });

  final String path;
  final BoxFit fit;
  final int? cacheHeight;
  final BorderRadius? borderRadius;
  final int fallbackSeed;

  bool get _isRemote => path.startsWith('http://') || path.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(Radii.md);
    final image = path.isEmpty
        ? _Fallback(seed: fallbackSeed)
        : _isRemote
            ? Image.network(
                path,
                fit: fit,
                cacheHeight: cacheHeight,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => _Fallback(seed: fallbackSeed),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      _Fallback(seed: fallbackSeed),
                      Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: progress.expectedTotalBytes == null
                                ? null
                                : progress.cumulativeBytesLoaded / progress.expectedTotalBytes!,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              )
            : Image.asset(
                path,
                fit: fit,
                cacheHeight: cacheHeight,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => _Fallback(seed: fallbackSeed),
              );

    return ClipRRect(borderRadius: radius, child: image);
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({this.seed = 0});

  final int seed;

  static const _palettes = [
    [Color(0xFF1B2340), Color(0xFF3A2A08)],
    [Color(0xFF2A1810), Color(0xFF0B0F1A)],
    [Color(0xFF10241E), Color(0xFF0B0F1A)],
    [Color(0xFF241A2E), Color(0xFF0E1420)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[seed % _palettes.length];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 26,
          color: AppColors.gold.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

/// Cover art with the running-time pill, media marker and progress overlay —
/// the exact composition used in every list so the language is consistent.
class SermonArtwork extends StatelessWidget {
  const SermonArtwork({
    super.key,
    required this.path,
    required this.durationSeconds,
    this.mediaBadge,
    this.isNew = false,
    this.offline = false,
    this.progress,
    this.borderRadius,
    this.cacheHeight,
    this.playIcon = true,
    this.seed = 0,
  });

  final String path;
  final int durationSeconds;
  final Widget? mediaBadge;
  final bool isNew;
  final bool offline;
  final double? progress;
  final BorderRadius? borderRadius;
  final int? cacheHeight;
  final bool playIcon;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(Radii.md);
    final showProgress = progress != null && progress! > 0.01;

    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CoverImage(path: path, cacheHeight: cacheHeight, fallbackSeed: seed, borderRadius: radius),
          // Legibility scrim at the bottom, always subtle so the art stays visible.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.55, 1.0],
                colors: [Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
          if (playIcon)
            Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.36),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
                ),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
              ),
            ),
          Positioned(
            left: 7,
            top: 7,
            child: Row(
              children: [
                if (offline) const _TinyTag(icon: Icons.download_done_rounded, label: ''),
                if (isNew) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: AppColors.madder,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Text(
                      'NEW',
                      style: TextStyle(
                        fontSize: 8.2,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (mediaBadge != null) Positioned(right: 7, top: 7, child: mediaBadge!),
          Positioned(
            left: 7,
            right: 7,
            bottom: showProgress ? 11 : 7,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.66),
                    borderRadius: BorderRadius.circular(4.5),
                  ),
                  child: Text(
                    Fmt.clockFromSeconds(durationSeconds),
                    style: const TextStyle(
                      fontSize: 9.4,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.15,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const Spacer(),
                if (showProgress)
                  Text(
                    '${(progress! * 100).round()}%',
                    style: TextStyle(
                      fontSize: 9.4,
                      fontWeight: FontWeight.w800,
                      color: Colors.white.withValues(alpha: 0.92),
                      height: 1.15,
                    ),
                  ),
              ],
            ),
          ),
          if (showProgress)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 3,
                color: Colors.white.withValues(alpha: 0.22),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress!.clamp(0.0, 1.0),
                  child: Container(color: AppColors.gold),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  const _TinyTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 3.5 : 5, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.offlineBadge,
        borderRadius: BorderRadius.circular(4.5),
      ),
      child: Icon(icon, size: 9.5, color: Colors.white),
    );
  }
}
