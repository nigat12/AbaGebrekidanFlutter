import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Warm, reverent palette inspired by Ethiopian parchment manuscripts,
/// illuminated gold leaf and deep indigo / madder pigments.
class AppColors {
  // Light — parchment & gold
  static const Color parchment = Color(0xFFFBFAF7);
  static const Color parchmentWarm = Color(0xFFF4EFE4);
  static const Color parchmentCard = Color(0xFFFFFFFF);
  static const Color parchmentBorder = Color(0xFFE7DFCE);

  // Dark — obsidian & candle-gold
  static const Color obsidian = Color(0xFF0D111B);
  static const Color obsidianElevated = Color(0xFF151C2B);
  static const Color obsidianCard = Color(0xFF1A2234);
  static const Color obsidianBorder = Color(0xFF273149);

  // Brand accents
  static const Color gold = Color(0xFFE0A93F);
  static const Color goldSoft = Color(0xFFF3CA74);
  static const Color deepGold = Color(0xFFB77E18);
  static const Color madder = Color(0xFFC95B4B);
  static const Color teal = Color(0xFF4B9E82);

  // Text
  static const Color ink = Color(0xFF17181C);
  static const Color inkMuted = Color(0xFF5D6270);
  static const Color cream = Color(0xFFF5F2EA);
  static const Color creamMuted = Color(0xFFA2ACC0);

  // Semantic badges
  static const Color videoBadge = Color(0xFFE07A3F);
  static const Color audioBadge = Color(0xFF5C8EE6);
  static const Color bothBadge = Color(0xFFE0A93F);
  static const Color offlineBadge = Color(0xFF4B9E82);

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF1C25E), Color(0xFFD4922A)],
  );

  static const LinearGradient heroScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.45, 1.0],
    colors: [
      Color(0x33000000),
      Color(0x880B0F1A),
      Color(0xEE0B0F1A),
    ],
  );
}

class AppFonts {
  static const String latin = 'Manrope';
  static const String ethiopic = 'NotoSansEthiopic';

  /// Picks the right font family based on whether the text contains Ethiopic
  /// characters (U+1200..U+137F).
  static String familyFor(String text) {
    for (final rune in text.runes) {
      if (rune >= 0x1200 && rune <= 0x137F) return ethiopic;
    }
    return latin;
  }
}

class Radii {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.obsidian : AppColors.parchment;
    final surface = isDark ? AppColors.obsidianElevated : AppColors.parchmentCard;
    final surfaceHigh = isDark ? AppColors.obsidianCard : AppColors.parchmentWarm;
    final border = isDark ? AppColors.obsidianBorder : AppColors.parchmentBorder;
    final onSurface = isDark ? AppColors.cream : AppColors.ink;
    final muted = isDark ? AppColors.creamMuted : AppColors.inkMuted;
    final primary = isDark ? AppColors.gold : AppColors.deepGold;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: isDark ? const Color(0xFF22170A) : Colors.white,
      primaryContainer: isDark ? const Color(0xFF3A2D14) : const Color(0xFFF8E7BE),
      onPrimaryContainer: isDark ? AppColors.goldSoft : const Color(0xFF3A2604),
      secondary: AppColors.teal,
      onSecondary: Colors.white,
      secondaryContainer: isDark ? const Color(0xFF1A3830) : const Color(0xFFD6F0E6),
      onSecondaryContainer: isDark ? const Color(0xFF8FE0C3) : const Color(0xFF0E382B),
      tertiary: AppColors.madder,
      onTertiary: Colors.white,
      error: const Color(0xFFD9534F),
      onError: Colors.white,
      errorContainer: isDark ? const Color(0xFF421C1B) : const Color(0xFFFCE3E2),
      onErrorContainer: isDark ? const Color(0xFFFFB4AB) : const Color(0xFF5C1513),
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: muted,
      surfaceContainerHighest: surfaceHigh,
      surfaceContainerHigh: surfaceHigh,
      outline: border,
      outlineVariant: border,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: isDark ? AppColors.parchment : AppColors.obsidian,
      onInverseSurface: isDark ? AppColors.ink : AppColors.cream,
      inversePrimary: AppColors.gold,
    );

    final baseText = _textTheme(onSurface, muted);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: AppFonts.latin,
      textTheme: baseText,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: bg,
        foregroundColor: onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: baseText.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          fontSize: 18,
          color: onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF0F1522) : AppColors.parchmentCard,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: isDark ? 0.22 : 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: primary, size: 23);
          }
          return IconThemeData(color: muted, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? primary : muted,
          );
        }),
      ),
      // Fixed globally: zero vertical padding squeeze + full minimumSize hit area
      // so text is never clipped inside fixed-height buttons and the entire button
      // surface is clickable.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: isDark ? const Color(0xFF22170A) : Colors.white,
          elevation: 0,
          minimumSize: const Size(64, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
          tapTargetSize: MaterialTapTargetSize.padded,
          alignment: Alignment.center,
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurface,
          minimumSize: const Size(64, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
          tapTargetSize: MaterialTapTargetSize.padded,
          alignment: Alignment.center,
          side: BorderSide(color: border),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          tapTargetSize: MaterialTapTargetSize.padded,
          alignment: Alignment.center,
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceHigh,
        selectedColor: primary.withValues(alpha: 0.22),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: onSurface),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.obsidianCard : AppColors.ink,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static TextTheme _textTheme(Color onSurface, Color muted) {
    return TextTheme(
      headlineLarge: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: onSurface, height: 1.2),
      headlineMedium: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: onSurface, height: 1.24),
      headlineSmall: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: onSurface, height: 1.26),
      titleLarge: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: onSurface, height: 1.28),
      titleMedium: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: onSurface, height: 1.3),
      titleSmall: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: onSurface, height: 1.3),
      bodyLarge: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: onSurface, height: 1.5),
      bodyMedium: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w500, color: onSurface, height: 1.5),
      bodySmall: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: muted, height: 1.4),
      labelLarge: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: onSurface, height: 1.2),
      labelMedium: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: muted, height: 1.2),
      labelSmall: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: muted, height: 1.2),
    );
  }
}
