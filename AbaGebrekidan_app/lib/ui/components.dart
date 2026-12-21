import 'package:flutter/material.dart';
import 'package:provider/provider.dart';


import '../models/sermon.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// Small pill that tells the user at a glance what a sermon offers:
/// VIDEO, AUDIO or VIDEO + AUDIO. This is the "which one has what" marker.
class MediaBadge extends StatelessWidget {
  const MediaBadge({
    super.key,
    required this.sermon,
    this.compact = false,
    this.onDark = false,
  });

  final Sermon sermon;
  final bool compact;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().strings;

    late final String label;
    late final IconData icon;
    late final Color color;

    if (sermon.hasVideo && sermon.hasAudio) {
      label = compact ? (t.isAmharic ? 'ቪዲዮ+ድምፅ' : 'VIDEO+AUDIO') : t.bothBadge;
      icon = Icons.play_circle_fill_rounded;
      color = AppColors.gold;
    } else if (sermon.hasVideo) {
      label = t.videoBadge;
      icon = Icons.videocam_rounded;
      color = AppColors.videoBadge;
    } else {
      label = t.audioBadge;
      icon = Icons.graphic_eq_rounded;
      color = AppColors.audioBadge;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 7.5, vertical: compact ? 2.5 : 3.5),
      decoration: BoxDecoration(
        color: onDark ? Colors.black.withValues(alpha: 0.55) : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: onDark ? Border.all(color: Colors.white.withValues(alpha: 0.18), width: 0.8) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 9.5 : 11, color: onDark ? Colors.white : color),
          SizedBox(width: compact ? 2.5 : 3.5),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 8.2 : 9.4,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              height: 1.1,
              color: onDark ? Colors.white : color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Status chips (NEW / OFFLINE) that appear on covers.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 9, color: Colors.white),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.6,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.55,
              color: Colors.white,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Open/closed style section header with an optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.icon,
    this.accent,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppFonts.familyFor(title);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: (accent ?? theme.colorScheme.primary).withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 16.5, color: accent ?? theme.colorScheme.primary),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontFamily: text,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: theme.colorScheme.primary,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(actionLabel!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 16),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Progress bar with rounded caps, used on cards and the mini player.
class ThinProgress extends StatelessWidget {
  const ThinProgress({
    super.key,
    required this.value,
    this.height = 3,
    this.color,
    this.background,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Stack(
        children: [
          Container(height: height, color: background ?? scheme.surfaceContainerHighest),
          FractionallySizedBox(
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(height: height, color: color ?? scheme.primary),
          ),
        ],
      ),
    );
  }
}

/// Circular "media icon" used for categories: an icon in a soft tinted circle.
class TintedIcon extends StatelessWidget {
  const TintedIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.iconSize = 21,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: color.withValues(alpha: 0.18), width: 0.9),
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}

/// Empty state used by library, downloads and search.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surfaceContainerHigh,
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Icon(icon, size: 32, color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: AppFonts.familyFor(title),
                fontWeight: FontWeight.w800,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 7),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  height: 1.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Formats a duration chip shown on covers ("18:32").
class DurationChip extends StatelessWidget {
  const DurationChip({super.key, required this.label, this.onDark = true});

  final String label;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: onDark ? Colors.black.withValues(alpha: 0.62) : Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          height: 1.15,
          letterSpacing: 0.2,
          color: onDark ? Colors.white : Colors.black87,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Screen-level fade-through animation so navigation feels instant yet alive.
class PageFade extends StatelessWidget {
  const PageFade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: child,
    );
  }
}
