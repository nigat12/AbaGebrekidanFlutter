import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../data/local_store.dart';
import '../models/sermon.dart';

/// Unified Push Notification Manager for both OneSignal and Firebase (FCM).
///
/// Features:
/// - Robust subscribe / unsubscribe in Settings (syncs OneSignal opt-in + tags
///   and Firebase topic subscriptions).
/// - Reliable deep-link queue: clicking a notification with `sermonId` (or
///   `item_id`) opens that exact sermon as soon as the catalogue is ready.
class NotificationService extends ChangeNotifier {
  NotificationService({required LocalStore store}) : _store = store;

  final LocalStore _store;

  NotificationConfig _config = const NotificationConfig();
  bool _subscribed = true;
  final Set<String> _subscribedTopics = <String>{};
  bool _initialized = false;
  String _statusMessage = 'Ready';

  String? _pendingSermonId;
  void Function(String sermonId)? _onOpenSermonRequested;

  bool get isSubscribed => _subscribed;
  Set<String> get subscribedTopics => Set.unmodifiable(_subscribedTopics);
  List<NotificationTopic> get availableTopics => _config.topics;
  String get statusMessage => _statusMessage;
  String? get pendingSermonId => _pendingSermonId;

  bool isTopicEnabled(String topicId) => _subscribed && _subscribedTopics.contains(topicId);

  /// Registers the navigation callback invoked whenever a notification with a
  /// target sermon ID is tapped.
  void registerDeepLinkHandler(void Function(String sermonId) handler) {
    _onOpenSermonRequested = handler;
    if (_pendingSermonId != null) {
      final target = _pendingSermonId!;
      _pendingSermonId = null;
      Future<void>.microtask(() => handler(target));
    }
  }

  Future<void> configure(NotificationConfig config, {required String languageCode}) async {
    _config = config;

    final savedMaster = _store.readPushEnabled();
    _subscribed = savedMaster ?? config.defaultSubscribed;

    final savedTopics = _store.readPushTopics();
    _subscribedTopics.clear();
    if (savedTopics != null) {
      _subscribedTopics.addAll(savedTopics);
    } else {
      for (final topic in config.topics) {
        if (topic.defaultEnabled) _subscribedTopics.add(topic.id);
      }
    }

    if (!_initialized) {
      _initialized = true;
      await _initProviders(languageCode: languageCode);
    }
    notifyListeners();
  }

  Future<void> _initProviders({required String languageCode}) async {
    if (kIsWeb) {
      _statusMessage = 'OneSignal + FCM (Web simulation ready)';
      notifyListeners();
      return;
    }

    // 1. Initialize OneSignal
    if (_config.oneSignalEnabled &&
        _config.oneSignalAppId.isNotEmpty &&
        _config.oneSignalAppId != '00000000-0000-0000-0000-000000000000') {
      try {
        OneSignal.initialize(_config.oneSignalAppId);
        OneSignal.Notifications.addClickListener((event) {
          final data = event.notification.additionalData;
          final sermonId = _extractSermonId(data);
          if (sermonId != null) {
            handleNotificationSermonTap(sermonId);
          }
        });
      } catch (e) {
        debugPrint('OneSignal init skipped: $e');
      }
    }

    // 2. Initialize Firebase Cloud Messaging
    if (_config.firebaseEnabled) {
      try {
        await Firebase.initializeApp();
        final messaging = FirebaseMessaging.instance;

        // Check if app was launched from a terminated state via FCM notification
        final initialMessage = await messaging.getInitialMessage();
        if (initialMessage != null) {
          final sermonId = _extractSermonId(initialMessage.data);
          if (sermonId != null) {
            handleNotificationSermonTap(sermonId);
          }
        }

        // Listen for background -> foreground notification taps
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          final sermonId = _extractSermonId(message.data);
          if (sermonId != null) {
            handleNotificationSermonTap(sermonId);
          }
        });
      } catch (e) {
        debugPrint('Firebase Messaging init fallback: $e');
      }
    }

    await _syncProviderSubscriptions(languageCode: languageCode);
  }

  String? _extractSermonId(Map<String, dynamic>? data) {
    if (data == null) return null;
    final raw = data['sermonId'] ?? data['item_id'] ?? data['sermon_id'] ?? data['id'];
    if (raw == null) return null;
    final str = raw.toString().trim();
    return str.isEmpty ? null : str;
  }

  /// Toggle master subscription in Settings (subscribes/unsubscribes both OneSignal & FCM).
  Future<void> setMasterSubscription(bool enabled, {required String languageCode}) async {
    _subscribed = enabled;
    await _store.writePushEnabled(enabled);
    await _syncProviderSubscriptions(languageCode: languageCode);
    notifyListeners();
  }

  /// Toggle individual notification topic in Settings.
  Future<void> toggleTopic(String topicId, bool enabled, {required String languageCode}) async {
    if (enabled) {
      _subscribedTopics.add(topicId);
    } else {
      _subscribedTopics.remove(topicId);
    }
    await _store.writePushTopics(_subscribedTopics);
    await _syncProviderSubscriptions(languageCode: languageCode);
    notifyListeners();
  }

  Future<void> _syncProviderSubscriptions({required String languageCode}) async {
    if (kIsWeb) {
      _statusMessage = _subscribed ? 'Subscribed (OneSignal + FCM)' : 'Unsubscribed';
      return;
    }

    // Sync OneSignal opt-in & tags
    if (_config.oneSignalEnabled) {
      try {
        if (_subscribed) {
          await OneSignal.Notifications.requestPermission(true);
          OneSignal.User.pushSubscription.optIn();
          OneSignal.User.addTagWithKey('language', languageCode);
          for (final topic in _config.topics) {
            OneSignal.User.addTagWithKey(
              'topic_${topic.id}',
              _subscribedTopics.contains(topic.id) ? '1' : '0',
            );
          }
        } else {
          OneSignal.User.pushSubscription.optOut();
        }
      } catch (_) {}
    }

    // Sync Firebase Cloud Messaging topics
    if (_config.firebaseEnabled) {
      try {
        final messaging = FirebaseMessaging.instance;
        if (_subscribed) {
          await messaging.requestPermission(alert: true, badge: true, sound: true);
          await messaging.subscribeToTopic('all_sermons');
          await messaging.subscribeToTopic('lang_$languageCode');
          for (final topic in _config.topics) {
            if (_subscribedTopics.contains(topic.id)) {
              await messaging.subscribeToTopic(topic.id);
            } else {
              await messaging.unsubscribeFromTopic(topic.id);
            }
          }
        } else {
          await messaging.unsubscribeFromTopic('all_sermons');
          for (final topic in _config.topics) {
            await messaging.unsubscribeFromTopic(topic.id);
          }
        }
      } catch (_) {}
    }

    _statusMessage = _subscribed ? 'Active (OneSignal + Firebase)' : 'Paused';
  }

  /// Routes directly to a specific sermon ID when a notification is clicked.
  void handleNotificationSermonTap(String sermonId) {
    final handler = _onOpenSermonRequested;
    if (handler != null) {
      handler(sermonId);
    } else {
      _pendingSermonId = sermonId;
    }
    notifyListeners();
  }
}
