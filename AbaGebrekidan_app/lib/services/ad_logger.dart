import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

/// Centralized logger for all ad SDK events (LevelPlay & AdMob).
/// Filter in terminal / Android Studio / Xcode with: `ADRELATED`
class AdLogger {
  AdLogger._();

  static const String tag = 'ADRELATED';

  static void info(String format, String event, [Object? details]) {
    final suffix = details != null ? ' | $details' : '';
    final message = '[$tag][$format] $event$suffix';
    debugPrint(message);
    developer.log(message, name: tag);
  }

  static void warn(String format, String event, [Object? details]) {
    final suffix = details != null ? ' | $details' : '';
    final message = '[$tag][WARN][$format] $event$suffix';
    debugPrint(message);
    developer.log(message, name: tag, level: 900);
  }

  static void error(
      String format,
      String event, [
        Object? err,
        StackTrace? stackTrace,
      ]) {
    final suffix = err != null ? ' | ERROR: $err' : '';
    final message = '[$tag][ERROR][$format] $event$suffix';
    debugPrint(message);
    developer.log(
      message,
      name: tag,
      level: 1000,
      error: err,
      stackTrace: stackTrace,
    );
  }
}
