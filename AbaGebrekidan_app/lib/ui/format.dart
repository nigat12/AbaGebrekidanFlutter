import 'package:flutter/material.dart';

import '../i18n/app_strings.dart';

/// Number / duration / date formatting that respects the active language.
class Fmt {
  const Fmt._();

  /// `1:05:09` or `5:09`. Used by players and cards.
  static String clock(Duration duration) {
    final total = duration.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
    return '$minutes:${two(seconds)}';
  }

  static String clockFromSeconds(int seconds) => clock(Duration(seconds: seconds));

  /// `48 min` / `1 hr 12 min` — friendlier than a raw clock on cards.
  static String duration(int seconds, AppStrings t) {
    if (seconds <= 0) return '—';
    final minutes = (seconds / 60).round();
    if (minutes < 60) return '$minutes ${t.minutesShort}';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (rest == 0) return '$hours ${t.hoursShort}';
    return '$hours ${t.hoursShort} $rest ${t.minutesShort}';
  }

  /// Compact play counts: 12.4K, 1.2M.
  static String count(int value) {
    if (value >= 1000000) {
      final v = value / 1000000;
      return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}M';
    }
    if (value >= 1000) {
      final v = value / 1000;
      return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}K';
    }
    return '$value';
  }

  /// Relative publish date, localised.
  static String relativeDate(DateTime date, AppStrings t) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes.clamp(1, 59);
      return '$m ${t.minutesAgo}';
    }
    if (diff.inHours < 24) {
      if (diff.inHours == 1) return t.oneHourAgo;
      return '${diff.inHours} ${t.hoursAgo}';
    }
    if (diff.inDays == 1) return t.yesterdayLabel;
    if (diff.inDays < 7) return '${diff.inDays} ${t.daysAgoShort}';
    if (diff.inDays < 35) return '${(diff.inDays / 7).floor()} ${t.weeksAgoShort}';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()} ${t.monthsAgoShort}';
    return '${date.year}';
  }

  /// Localised absolute date for the detail page.
  static String fullDate(DateTime date, AppStrings t) {
    const monthsEn = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    if (t.isAmharic) {
      return '${date.day} ${monthsEn[date.month - 1]} ${date.year}';
    }
    return '${monthsEn[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Human storage label (kept here so UI never imports data helpers directly).
  static String bytes(int value) {
    if (value <= 0) return '0 MB';
    const units = ['B', 'KB', 'MB', 'GB'];
    var size = value.toDouble();
    var unit = 0;
    while (size >= 1024 && unit < units.length - 1) {
      size /= 1024;
      unit++;
    }
    final digits = (size >= 100 || unit == 0) ? 0 : 1;
    return '${size.toStringAsFixed(digits)} ${units[unit]}';
  }
}

/// Quick, consistent page padding.
EdgeInsets pagePadding(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final horizontal = width > 900 ? 48.0 : (width > 600 ? 32.0 : 18.0);
  return EdgeInsets.symmetric(horizontal: horizontal);
}

double contentMaxWidth(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width > 1200) return 1100;
  if (width > 800) return 760;
  return width;
}

/// Fade + slight rise used for staggered list reveals.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 380),
    this.offset = 14,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration + delay,
      curve: Interval(
        delay.inMilliseconds / (duration + delay).inMilliseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - value) * offset),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
