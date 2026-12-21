import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../models/sermon.dart';
import 'blob_url.dart';
import 'io_helper.dart';

/// Where the resolved media is actually playing from (useful for logs & debugging).
enum PlaybackSourceType {
  offlineFile,
  bundledAsset,
  youtubeStream,
  serverStream,
}

/// A track resolved to something a player can open.
class ResolvedMedia {
  const ResolvedMedia({
    required this.uri,
    required this.isAsset,
    required this.sourceType,
    this.youtubeId,
    this.fallbackServerUri,
    this.headers,
  });

  final String uri;
  final bool isAsset;
  final PlaybackSourceType sourceType;

  /// Populated when `sourceType == PlaybackSourceType.youtubeStream`.
  final String? youtubeId;

  /// Server MP4 fallback URL if YouTube embed fails or is restricted.
  final String? fallbackServerUri;

  final Map<String, String>? headers;
}

class DownloadProgress {
  const DownloadProgress({
    required this.written,
    required this.total,
    this.done = false,
    this.path,
    this.error,
  });

  const DownloadProgress.failed(String message)
      : written = 0,
        total = 0,
        done = false,
        path = null,
        error = message;

  final int written;
  final int total;
  final bool done;
  final String? path;
  final String? error;

  double get fraction => total <= 0 ? 0 : (written / total).clamp(0.0, 1.0);
  bool get isFailure => error != null;
}

/// Resolves, streams, downloads and caches sermon media with full diagnostic logging.
class MediaResolver {
  MediaResolver({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final Map<String, Uint8List> _bytesCache = {};

  static const String _downloadFolder = 'downloads';

  void _log(String message) {
    debugPrint('🎬 [MediaResolver] $message');
  }

  Future<String> downloadPath(String sermonId, MediaKind kind, String extension) async {
    final base = await getApplicationSupportDirectory();
    final folder = '${base.path}/$_downloadFolder';
    await ensureDirectory(folder);
    return '$folder/${sermonId}_${kind.name}.$extension';
  }

  /// Extracts a valid 11-character YouTube video ID from either a raw ID or full URL.
  static String? extractYoutubeId(String? rawId, String? rawUrl) {
    final idCandidate = (rawId ?? '').trim();
    if (idCandidate.length == 11 && !idCandidate.contains('/')) {
      return idCandidate;
    }
    if (idCandidate.isNotEmpty) {
      final converted = YoutubePlayer.convertUrlToId(idCandidate);
      if (converted != null && converted.isNotEmpty) return converted;
    }
    final urlCandidate = (rawUrl ?? '').trim();
    if (urlCandidate.isNotEmpty) {
      final converted = YoutubePlayer.convertUrlToId(urlCandidate);
      if (converted != null && converted.isNotEmpty) return converted;
    }
    return null;
  }

  /// Resolve a playable target and log the exact source in the console.
  Future<ResolvedMedia> resolve(
      Sermon sermon,
      MediaKind kind, {
        String? downloadedPath,
        bool forceServerVideo = false,
      }) async {
    final track = sermon.trackFor(kind);
    if (track == null) {
      _log('❌ ERROR: Sermon #${sermon.id} has no ${kind.name} track.');
      throw StateError('Sermon ${sermon.id} has no ${kind.name} track');
    }

    final ytId = extractYoutubeId(
      track.youtubeVideoId ?? sermon.youtubeVideoId,
      track.youtubeVideoUrl ?? sermon.youtubeVideoUrl,
    );

    _log(
      '------------------------------------------------------------\n'
          '🎬 [MediaResolver] Resolving playback for Sermon #${sermon.id} ("${sermon.title.en}")\n'
          '   • Requested Kind : ${kind.name.toUpperCase()}\n'
          '   • Track videoType: ${track.videoType ?? sermon.videoType}\n'
          '   • YouTube ID     : ${ytId ?? "none"}\n'
          '   • Server URL     : ${track.url}',
    );

    // 1. Offline downloaded file takes priority
    if (downloadedPath != null && downloadedPath.isNotEmpty && !kIsWeb) {
      if (await fileExists(downloadedPath)) {
        _log('✅ PLAYING FROM: OFFLINE DOWNLOADED FILE -> $downloadedPath');
        return ResolvedMedia(
          uri: downloadedPath,
          isAsset: false,
          sourceType: PlaybackSourceType.offlineFile,
        );
      } else {
        _log('⚠️ Offline path was recorded ($downloadedPath) but file does not exist on disk.');
      }
    }

    // 2. Bundled sample media (`asset:assets/...`)
    if (track.isAsset) {
      if (kIsWeb) {
        final bytes = await fetchBytes(track);
        final blob = await createBlobUrlFromBytes(
          bytes,
          track.mimeType ?? (kind == MediaKind.video ? 'video/mp4' : 'audio/mpeg'),
        );
        if (blob.isNotEmpty) {
          _log('✅ PLAYING FROM: BUNDLED ASSET (Web Blob) -> ${track.resolvedUri}');
          return ResolvedMedia(
            uri: blob,
            isAsset: true,
            sourceType: PlaybackSourceType.bundledAsset,
          );
        }
      }
      _log('✅ PLAYING FROM: BUNDLED LOCAL ASSET -> ${track.resolvedUri}');
      return ResolvedMedia(
        uri: track.resolvedUri,
        isAsset: true,
        sourceType: PlaybackSourceType.bundledAsset,
      );
    }

    // 3. Online Video Streaming -> Official YouTube IFrame Player (instant, no scraping timeout)
    if (kind == MediaKind.video && !forceServerVideo && !kIsWeb && ytId != null) {
      _log(
        '✅ PLAYING FROM: YOUTUBE OFFICIAL PLAYER (videoId="$ytId")\n'
            '   • Fallback Server MP4 (if YouTube errors): ${track.resolvedUri}',
      );
      return ResolvedMedia(
        uri: 'https://www.youtube.com/watch?v=$ytId',
        isAsset: false,
        sourceType: PlaybackSourceType.youtubeStream,
        youtubeId: ytId,
        fallbackServerUri: track.resolvedUri.isNotEmpty ? track.resolvedUri : null,
      );
    }

    // 4. Server stream URL (`audio_url` or `video_url`)
    _log('✅ PLAYING FROM: SERVER STREAM (${kind.name.toUpperCase()}) -> ${track.resolvedUri}');
    return ResolvedMedia(
      uri: track.resolvedUri,
      isAsset: false,
      sourceType: PlaybackSourceType.serverStream,
      headers: track.mimeType == null ? null : {'Accept': track.mimeType!},
    );
  }

  /// Raw bytes for a track: from the asset bundle or over the network (`track.resolvedUri` on your server).
  Future<Uint8List> fetchBytes(MediaTrack track) async {
    final cached = _bytesCache[track.url];
    if (cached != null) return cached;

    late final Uint8List bytes;
    if (track.isAsset) {
      final data = await rootBundle.load(track.resolvedUri);
      bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } else {
      final response = await _client.get(Uri.parse(track.resolvedUri));
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}', Uri.parse(track.resolvedUri));
      }
      bytes = response.bodyBytes;
    }
    _bytesCache[track.url] = bytes;
    return bytes;
  }

  /// Streams a download from your server (`audio_url` / `video_url`) and reports genuine byte progress.
  Stream<DownloadProgress> download(
      Sermon sermon,
      MediaKind kind, {
        required String targetPath,
        bool paced = false,
      }) async* {
    final track = sermon.trackFor(kind);
    if (track == null || !track.canDownloadFromServer) {
      _log('❌ Download rejected: Sermon #${sermon.id} has no server URL for ${kind.name}.');
      yield const DownloadProgress.failed('This sermon has no downloadable track on server.');
      return;
    }

    _log(
      '⬇️ Starting download for Sermon #${sermon.id} (${kind.name}) '
          'from SERVER URL: ${track.resolvedUri} -> $targetPath',
    );

    try {
      final lastSlash = targetPath.lastIndexOf('/');
      if (lastSlash > 0) {
        await ensureDirectory(targetPath.substring(0, lastSlash));
      }

      if (track.isAsset) {
        final bytes = await fetchBytes(track);
        final total = bytes.lengthInBytes;
        if (total == 0) {
          yield const DownloadProgress.failed('The media file is empty.');
          return;
        }

        const chunk = 1 << 16;
        var written = 0;
        yield DownloadProgress(written: 0, total: total);
        while (written < total) {
          final end = (written + chunk) > total ? total : written + chunk;
          written = end;
          yield DownloadProgress(written: written, total: total);
          if (paced) {
            await Future<void>.delayed(const Duration(milliseconds: 28));
          }
        }

        await writeBinaryFile(targetPath, bytes);
        _log('✅ Bundled asset download saved to $targetPath ($total bytes)');
        yield DownloadProgress(written: total, total: total, done: true, path: targetPath);
        return;
      }

      final request = http.Request('GET', Uri.parse(track.resolvedUri));
      final response = await _client.send(request);
      if (response.statusCode >= 400) {
        _log('❌ Server download failed with HTTP ${response.statusCode} for ${track.resolvedUri}');
        yield DownloadProgress.failed('HTTP ${response.statusCode}');
        return;
      }

      final expectedTotal = response.contentLength ?? track.sizeBytes;
      final builder = BytesBuilder(copy: false);
      var written = 0;

      yield DownloadProgress(written: 0, total: expectedTotal);
      await for (final chunk in response.stream) {
        builder.add(chunk);
        written += chunk.length;
        yield DownloadProgress(
          written: written,
          total: expectedTotal > 0 ? expectedTotal : written,
        );
      }

      final bytes = builder.takeBytes();
      if (bytes.isEmpty) {
        yield const DownloadProgress.failed('The downloaded media file is empty.');
        return;
      }

      await writeBinaryFile(targetPath, bytes);
      _log('✅ Server download complete: $targetPath (${bytes.length} bytes)');
      yield DownloadProgress(
        written: bytes.length,
        total: bytes.length,
        done: true,
        path: targetPath,
      );
    } catch (e) {
      _log('❌ Download exception for Sermon #${sermon.id}: $e');
      yield DownloadProgress.failed(_friendly(e));
    }
  }

  Future<void> deleteDownloaded(String path) async {
    try {
      await deleteFileIfExists(path);
      _log('🗑️ Deleted offline file: $path');
    } catch (e) {
      if (kDebugMode) debugPrint('deleteDownloaded failed: $e');
    }
  }

  String _friendly(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socket') || text.contains('network') || text.contains('connection')) {
      return 'Network error while downloading. Please check your internet connection.';
    }
    if (text.contains('http 404')) {
      return 'Media file was not found on the server.';
    }
    return 'Could not download this sermon. Please try again.';
  }
}
