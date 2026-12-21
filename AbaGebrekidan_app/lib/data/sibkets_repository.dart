import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sermon.dart';
import '../services/ad_logger.dart';

/// Central API Configuration.
/// Point `baseUrl` to your deployed `sibkets.php` endpoint.
class ApiConfig {
  /// Replace `your-domain.com` with your live domain hosting `sibkets.php`:
  static const String baseUrl = 'https://test.nigatsystems.com/sibketsapi.php';

  /// Request timeout for the catalogue fetch.
  static const Duration timeout = Duration(seconds: 15);

  /// If `true`, falls back to the last cached API response on disk when offline,
  /// and if no cache exists yet, falls back to `assets/data/sibkets.json`.
  /// Set to `false` if you want a hard error screen when the server is unreachable
  /// on first launch.
  static const bool useBundledFallbackIfOffline = true;
}

class CatalogueException implements Exception {
  const CatalogueException(this.message, {this.details});

  final String message;
  final String? details;

  @override
  String toString() => message;
}

abstract class SibketsRepository {
  Future<SibketsPayload> loadCatalogue();

  /// Fires a lightweight background ping to increment `play_count` in MySQL.
  Future<void> recordPlayOnServer(String sermonId);

  /// Fires a lightweight background ping to increment `download_count` in MySQL.
  Future<void> recordDownloadOnServer(String sermonId);
}

/// Production repository that fetches the live catalogue from your PHP API
/// (`ApiConfig.baseUrl`), caches the latest response on device for offline
/// startup, and reports play/download counts back to MySQL.
class AssetOrRemoteSibketsRepository implements SibketsRepository {
  AssetOrRemoteSibketsRepository({
    this.endpointUrl = ApiConfig.baseUrl,
    this.assetPath = 'assets/data/sibkets.json',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String endpointUrl;
  final String assetPath;
  final http.Client _client;

  static const String _kCachedApiJson = 'cache.sibkets.api.json.v2';

  bool get _hasValidRemoteUrl =>
      endpointUrl.trim().isNotEmpty &&
          !endpointUrl.contains('xx.xx.com') &&
          !endpointUrl.contains('your-domain.com') &&
          (endpointUrl.startsWith('http://') || endpointUrl.startsWith('https://'));

  @override
  Future<SibketsPayload> loadCatalogue() async {
    // 1. Try fetching fresh data from your live PHP API endpoint
    if (_hasValidRemoteUrl) {
      try {
        final uri = Uri.parse(endpointUrl.trim());
        final response = await _client
            .get(
          uri,
          headers: const {'Accept': 'application/json'},
        )
            .timeout(ApiConfig.timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final rawJson = utf8.decode(response.bodyBytes);
          final decoded = json.decode(rawJson);
          if (decoded is Map<String, dynamic>) {
            final payload = SibketsPayload.fromJson(decoded);
            if (payload.sermons.isNotEmpty) {
              AdLogger.info(
                'ConfigSource',
                'Loaded live AdConfig from PHP API ($endpointUrl)',
                'enabled=${payload.adConfig.enabled}, '
                    'appKeyAndroid=${payload.adConfig.levelPlay.androidAppKey}, '
                    'banner=${payload.adConfig.levelPlay.bannerAdUnitId}, '
                    'interstitial=${payload.adConfig.levelPlay.interstitialAdUnitId}, '
                    'rewarded=${payload.adConfig.levelPlay.rewardedAdUnitId}, '
                    'native=${payload.adConfig.levelPlay.nativeAdUnitId}',
              );
              unawaited(_saveApiCache(rawJson));
              return payload;
            }
          }
          throw const CatalogueException(
            'The server returned an invalid or empty sermon catalogue.',
          );
        } else {
          throw CatalogueException(
            'Server returned HTTP ${response.statusCode}.',
            details: 'Endpoint: $endpointUrl',
          );
        }
      } catch (e) {
        debugPrint('Live API fetch failed ($e) — checking offline cache...');
        // 2. If user is offline or server is temporarily unreachable, load last cached API response
        final cached = await _readApiCache();
        if (cached != null) {
          AdLogger.info(
            'ConfigSource',
            'Loaded AdConfig from cached API payload',
            'appKeyAndroid=${cached.adConfig.levelPlay.androidAppKey}',
          );
          return cached;
        }
        if (!ApiConfig.useBundledFallbackIfOffline) {
          if (e is CatalogueException) rethrow;
          throw CatalogueException(
            'Could not connect to the sermon server.',
            details: e.toString(),
          );
        }
      }
    } else {
      AdLogger.warn(
        'ConfigSource',
        'ApiConfig.baseUrl ($endpointUrl) is still a placeholder URL — checking cache/bundled JSON',
      );
      final cached = await _readApiCache();
      if (cached != null) return cached;
    }

    // 3. Fallback to bundled `assets/data/sibkets.json`
    try {
      final raw = await rootBundle.loadString(assetPath);
      final decoded = json.decode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const CatalogueException('Catalogue root is not a JSON object.');
      }
      final payload = SibketsPayload.fromJson(decoded);
      if (payload.sermons.isEmpty) {
        throw const CatalogueException('The catalogue contains no sermons.');
      }
      AdLogger.info(
        'ConfigSource',
        'Loaded AdConfig from bundled asset ($assetPath) — overriding placeholder LevelPlay IDs if needed',
        'appKeyAndroid=${payload.adConfig.levelPlay.androidAppKey}',
      );
      return payload;
    } on CatalogueException {
      rethrow;
    } catch (e) {
      throw CatalogueException(
        'Could not load the sermons catalogue.',
        details: e.toString(),
      );
    }
  }

  @override
  Future<void> recordPlayOnServer(String sermonId) async {
    if (!_hasValidRemoteUrl) return;
    try {
      final uri = _buildActionUri('play', sermonId);
      await _client.post(uri).timeout(const Duration(seconds: 6));
    } catch (_) {
      // Ignore network errors for background analytics pings
    }
  }

  @override
  Future<void> recordDownloadOnServer(String sermonId) async {
    if (!_hasValidRemoteUrl) return;
    try {
      final uri = _buildActionUri('download', sermonId);
      await _client.post(uri).timeout(const Duration(seconds: 6));
    } catch (_) {
      // Ignore network errors for background analytics pings
    }
  }

  Uri _buildActionUri(String action, String sermonId) {
    final base = Uri.parse(endpointUrl.trim());
    final nextQuery = Map<String, String>.from(base.queryParameters)
      ..['action'] = action
      ..['id'] = sermonId;
    return base.replace(queryParameters: nextQuery);
  }

  Future<void> _saveApiCache(String rawJson) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCachedApiJson, rawJson);
    } catch (_) {}
  }

  Future<SibketsPayload?> _readApiCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCachedApiJson);
      if (raw == null || raw.isEmpty) return null;
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) {
        final payload = SibketsPayload.fromJson(decoded);
        if (payload.sermons.isNotEmpty) return payload;
      }
    } catch (_) {}
    return null;
  }
}
