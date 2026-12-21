import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data/local_store.dart';
import 'data/media_resolver.dart';
import 'data/sibkets_repository.dart';
import 'services/ad_service.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'state/playback_controller.dart';
import 'theme/app_theme.dart';
import 'ui/screens/detail_screen.dart';
import 'ui/screens/root_shell.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
  ));

  final store = await LocalStore.open();
  final resolver = MediaResolver();
  final appState = AppState(
    repository: AssetOrRemoteSibketsRepository(),
    store: store,
    mediaResolver: resolver,
  );
  final adService = AdService();
  final notificationService = NotificationService(store: store);

  // Sync language & ad config changes automatically
  appState.addListener(() {
    adService.updateLanguage(appState.language.code);
    adService.updateConfig(appState.adConfig);
  });

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: appState),
        ChangeNotifierProvider<PlaybackController>(
          create: (_) => PlaybackController(appState: appState),
        ),
        ChangeNotifierProvider<AdService>.value(value: adService),
        ChangeNotifierProvider<NotificationService>.value(value: notificationService),
      ],
      child: const SibketsApp(),
    ),
  );

  await appState.bootstrap();
  await adService.configure(
    config: appState.adConfig,
    languageCode: appState.language.code,
  );
  await notificationService.configure(
    appState.notificationConfig,
    languageCode: appState.language.code,
  );

  // Register deep-link handler so tapping any OneSignal / Firebase notification
  // opens the target sermon item immediately.
  notificationService.registerDeepLinkHandler((sermonId) {
    final sermon = appState.sermonById(sermonId);
    final nav = appNavigatorKey.currentState;
    if (sermon != null && nav != null) {
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => SermonDetailScreen(sermon: sermon),
        ),
      );
    }
  });
}

class SibketsApp extends StatelessWidget {
  const SibketsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'Aba Gebrekidan Sibkets',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: app.themeMode,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final scale = media.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.35);
        return MediaQuery(
          data: media.copyWith(textScaler: scale),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const RootShell(),
    );
  }
}
