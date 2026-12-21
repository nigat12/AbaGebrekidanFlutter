import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../state/playback_controller.dart';
import '../../theme/app_theme.dart';
import '../screens/explore_screen.dart';
import '../screens/home_screen.dart';
import '../screens/library_screen.dart';
import '../screens/player_screen.dart';
import '../screens/saved_screen.dart';
import '../screens/settings_screen.dart';
import '../widgets/ad_widgets.dart';
import '../widgets/mini_player.dart';

/// The shell that hosts the five destinations plus the persistent mini player
/// and Unity LevelPlay banner without any empty spacer gap.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final playback = context.watch<PlaybackController>();
    final t = app.strings;
    final theme = Theme.of(context);

    if (app.hasError && !app.isReady) {
      return _StartupError(
        title: app.errorTitle,
        details: app.errorDetails,
        strings: t,
        onRetry: app.retry,
      );
    }
    if (!app.isReady) {
      return const _SplashScreen();
    }

    final pages = <Widget>[
      const HomeScreen(),
      const ExploreScreen(),
      const LibraryScreen(),
      const SavedScreen(),
      const SettingsScreen(),
    ];

    final showMiniPlayer = playback.hasMedia;

    return Scaffold(
      extendBody: false,
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Material(
        color: theme.navigationBarTheme.backgroundColor ?? theme.colorScheme.surface,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showMiniPlayer)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                child: MiniPlayer(
                  onOpen: () => _openNowPlaying(context),
                  onClose: () => playback.close(),
                ),
              ),
            const LevelPlayBannerBar(),
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.navigationBarTheme.backgroundColor ?? theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.8),
                ),
              ),
              child: SafeArea(
                top: false,
                child: NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  destinations: [
                    NavigationDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home_rounded),
                      label: t.navHome,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.explore_outlined),
                      selectedIcon: const Icon(Icons.explore_rounded),
                      label: t.navExplore,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.library_music_outlined),
                      selectedIcon: const Icon(Icons.library_music_rounded),
                      label: t.navLibrary,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.download_outlined),
                      selectedIcon: const Icon(Icons.download_rounded),
                      label: t.navSaved,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.settings_outlined),
                      selectedIcon: const Icon(Icons.settings_rounded),
                      label: t.navSettings,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openNowPlaying(BuildContext context) {
    final playback = context.read<PlaybackController>();
    final sermon = playback.sermon;
    if (sermon == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(sermon: sermon, initialKind: playback.kind),
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: theme.brightness == Brightness.dark
                ? const [Color(0xFF0B0F1A), Color(0xFF15203A)]
                : const [Color(0xFFFBFAF7), Color(0xFFF3ECDC)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  gradient: AppColors.goldGradient,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.35),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(18),
                child: Image.asset(
                  'assets/images/app_icon_foreground.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.church_rounded,
                    color: Color(0xFF22170A),
                    size: 46,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'አባ ገብረኪዳን ስብከት',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: AppFonts.ethiopic,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Aba Gebrekidan Sibkets',
                style: theme.textTheme.bodySmall?.copyWith(
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 34),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({
    required this.title,
    required this.details,
    required this.strings,
    required this.onRetry,
  });

  final String title;
  final String? details;
  final dynamic strings;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 46, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (details != null) ...[
                const SizedBox(height: 8),
                Text(
                  details!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => onRetry(),
                child: Text('${strings.retry}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
