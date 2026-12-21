import 'dart:async';

import 'package:audioplayers/audioplayers.dart' hide PlayerState;
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../data/media_resolver.dart';
import '../models/sermon.dart';
import '../state/app_state.dart';

/// Android only: how the YouTube WebView is composited.
///
/// `true`  = Hybrid Composition (WebView drawn natively; best video fidelity,
///           but sensitive to how many frames Flutter itself produces).
/// `false` = Texture layer (WebView drawn into a Flutter texture).
///
/// Which one is smoother depends on the device / Android version, so this is
/// a single switch you can A/B test in a profile or release build.
const bool kYoutubeUseHybridComposition = false;

/// Unified playback engine supporting:
/// 1. Official YouTube IFrame Player (`YoutubePlayerController`)
/// 2. Native `VideoPlayerController` for offline downloaded MP4s & server MP4 fallback
/// 3. `AudioPlayer` for server MP3 streams & offline downloaded MP3s
///
/// Position model
/// --------------
/// All three engines feed their reported position into ONE media clock:
///
///   live position = anchor + (monotonic time since anchor) * speed
///
/// * Engine reports only *correct* the clock (small drift is slewed in gently,
///   big drift re-anchors), they never drive the UI directly.
/// * The clock only runs while playing, not buffering/preparing/seeking and
///   while engine reports are actually arriving, so it can never run ahead of
///   a stalled video and then snap back.
/// * The UI is updated on exact media-second boundaries (max ~5x/sec), so the
///   time counter ticks evenly and Flutter renders very few frames while the
///   video is playing.
class PlaybackController extends ChangeNotifier {
  PlaybackController({required AppState appState}) : _appState = appState;

  final AppState _appState;

  Sermon? _sermon;
  MediaKind? _kind;
  VideoPlayerController? _video;
  YoutubePlayerController? _youtube;
  AudioPlayer? _audio;
  StreamSubscription<Duration>? _audioPositionSub;
  StreamSubscription<void>? _audioCompleteSub;
  StreamSubscription<Duration>? _audioDurationSub;

  ResolvedMedia? _resolved;
  Timer? _progressTimer;
  Timer? _sleepTimer;
  Timer? _uiTimer;
  Timer? _bufferUiTimer;

  bool _preparing = false;

  /// Debounced buffering flag used by the UI (spinner).
  bool _buffering = false;

  /// Immediate buffering flag used by the media clock.
  bool _engineBuffering = false;

  bool _playing = false;
  String? _error;
  Duration _duration = Duration.zero;
  double _speed = 1.0;
  bool _ytReadyHandled = false;
  bool _completedNotified = false;
  Duration? _resumeTarget;
  Duration? _sleepRemaining;
  bool _sleepAtEndOfSermon = false;

  // ------------------------------------------------------------ media clock --

  static const int _seekGuardMs = 2500;
  static const int _seekToleranceMs = 1500;
  static const int _stallAfterMs = 1500;
  static const int _hardResyncUs = 600 * 1000;
  static const double _slewFactor = 0.15;
  static const int _bufferSpinnerDelayMs = 400;

  Duration _anchorPos = Duration.zero;
  final Stopwatch _clock = Stopwatch();
  final Stopwatch _sinceReport = Stopwatch();
  bool _clockRunning = false;

  /// True until the engine proves it is really producing position reports.
  bool _stalled = true;

  Stopwatch? _seekGuard;
  Duration? _seekTarget;

  Duration _lastYtReported = Duration.zero;
  Duration _lastVideoReported = Duration.zero;

  /// Position & duration notifiers so ONLY the scrubber rebuilds on ticks.
  final ValueNotifier<Duration> _positionNotifier = ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<Duration> _durationNotifier = ValueNotifier<Duration>(Duration.zero);

  ValueListenable<Duration> get positionListenable => _positionNotifier;
  ValueListenable<Duration> get durationListenable => _durationNotifier;

  Sermon? get sermon => _sermon;
  MediaKind? get kind => _kind;
  bool get isPreparing => _preparing;
  bool get isBuffering => _buffering;
  bool get isPlaying => _playing;
  String? get error => _error;
  Duration get position => _clampToDuration(_livePosition);
  Duration get duration => _duration;
  double get speed => _speed;
  VideoPlayerController? get videoController => _video;
  YoutubePlayerController? get youtubeController => _youtube;
  ResolvedMedia? get resolvedMedia => _resolved;
  Duration? get resumeTarget => _resumeTarget;
  Duration? get sleepRemaining => _sleepRemaining;
  bool get sleepAtEnd => _sleepAtEndOfSermon;
  bool get hasMedia => _sermon != null;

  bool get isYoutubeActive => _kind == MediaKind.video && _youtube != null;

  bool get hasVideoSurface =>
      _kind == MediaKind.video &&
          (_youtube != null || (_video != null && _video!.value.isInitialized));

  double get progressFraction {
    if (_duration.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
  }

  Duration get _livePosition {
    if (!_clockRunning) return _anchorPos;
    final advancedUs = (_clock.elapsedMicroseconds * _speed).round();
    return _anchorPos + Duration(microseconds: advancedUs);
  }

  Duration _clampToDuration(Duration p) {
    if (p < Duration.zero) return Duration.zero;
    if (_duration > Duration.zero && p > _duration) return _duration;
    return p;
  }

  bool get _inSeekGuard {
    final guard = _seekGuard;
    if (guard == null) return false;
    if (guard.elapsedMilliseconds < _seekGuardMs) return true;
    _seekGuard = null;
    _seekTarget = null;
    return false;
  }

  void _anchorTo(Duration pos) {
    _anchorPos = _clampToDuration(pos);
    _clock.reset(); // keeps running state
  }

  /// Hard jump (seek / open / completion): re-anchor and force a UI update.
  void _jumpTo(Duration pos) {
    _anchorTo(pos);
    _publishPosition(force: true);
  }

  /// Starts or stops the media clock so it matches the real engine state.
  void _syncClock() {
    final shouldRun = _playing &&
        !_engineBuffering &&
        !_preparing &&
        !_stalled &&
        _error == null &&
        !_inSeekGuard;
    if (shouldRun == _clockRunning) return;

    if (shouldRun) {
      _clock
        ..reset()
        ..start();
      _sinceReport
        ..reset()
        ..start();
      _clockRunning = true;
      _scheduleUiTick();
    } else {
      _anchorPos = _clampToDuration(_livePosition);
      _clockRunning = false;
      _clock
        ..stop()
        ..reset();
      _uiTimer?.cancel();
      _uiTimer = null;
      _publishPosition();
    }
  }

  /// Pushes the live position to the scrubber.
  ///
  /// Skips updates that would not be visible, and never moves the displayed
  /// time backwards for small corrections (it simply waits for playback to
  /// catch up), so the counter never flickers 12:05 -> 12:04 -> 12:05.
  void _publishPosition({bool force = false}) {
    final pos = _clampToDuration(_livePosition);
    final shown = _positionNotifier.value;
    if (!force) {
      final deltaMs = pos.inMilliseconds - shown.inMilliseconds;
      if (deltaMs < 0 && deltaMs > -1000) return;
      if (deltaMs.abs() < 200 && pos.inSeconds == shown.inSeconds) return;
    }
    _positionNotifier.value = pos;
  }

  /// Schedules the next scrubber update exactly on the next media-second
  /// boundary (or after 250ms, whichever comes first).
  void _scheduleUiTick() {
    _uiTimer?.cancel();
    _uiTimer = null;
    if (!_clockRunning) return;
    final posMs = _livePosition.inMilliseconds;
    final toNextSecondMs = 1000 - (posMs % 1000);
    final speed = _speed <= 0 ? 1.0 : _speed;
    final delayMs = ((toNextSecondMs / speed).ceil() + 4).clamp(40, 250);
    _uiTimer = Timer(Duration(milliseconds: delayMs), _onUiTick);
  }

  void _onUiTick() {
    _uiTimer = null;
    if (!_clockRunning) return;
    if (_sinceReport.elapsedMilliseconds > _stallAfterMs) {
      // Engine stopped reporting (silent stall) -> freeze instead of drifting.
      _stalled = true;
      _syncClock();
      return;
    }
    _publishPosition();
    _scheduleUiTick();
  }

  /// Single entry point for position reports from YouTube / video / audio.
  void _onEngineReport(Duration reported) {
    _sinceReport.reset();
    final wasStalled = _stalled;
    _stalled = false;

    if (_inSeekGuard) {
      final target = _seekTarget ?? _anchorPos;
      final offMs = (reported.inMilliseconds - target.inMilliseconds).abs();
      if (offMs > _seekToleranceMs) return; // stale pre-seek report
      _seekGuard = null;
      _seekTarget = null;
      _anchorTo(reported);
    } else if (!_clockRunning || wasStalled) {
      _anchorTo(reported);
    } else {
      final driftUs = reported.inMicroseconds - _livePosition.inMicroseconds;
      if (driftUs.abs() > _hardResyncUs) {
        _anchorTo(reported);
      } else {
        // Gentle correction: invisible to the user, converges in < 1 second.
        _anchorPos += Duration(microseconds: (driftUs * _slewFactor).round());
      }
    }

    _syncClock();
    _publishPosition();
  }

  void _setPlaying(bool value) {
    if (value == _playing) return;
    _playing = value;
    // Wait for the first real report before the clock starts moving.
    if (value) _stalled = true;
  }

  /// Updates the immediate buffering flag. The UI flag ([isBuffering]) only
  /// turns on if buffering lasts longer than [_bufferSpinnerDelayMs].
  /// Returns true when the UI flag changed synchronously.
  bool _setEngineBuffering(bool value) {
    if (value == _engineBuffering) return false;
    _engineBuffering = value;
    _bufferUiTimer?.cancel();
    _bufferUiTimer = null;
    if (!value) {
      if (_buffering) {
        _buffering = false;
        return true;
      }
      return false;
    }
    _bufferUiTimer = Timer(const Duration(milliseconds: _bufferSpinnerDelayMs), () {
      _bufferUiTimer = null;
      if (_engineBuffering && !_buffering) {
        _buffering = true;
        notifyListeners();
      }
    });
    return false;
  }

  void _clearBuffering() {
    _bufferUiTimer?.cancel();
    _bufferUiTimer = null;
    _engineBuffering = false;
    _buffering = false;
  }

  void _updateDuration(Duration newDur) {
    if (newDur.inMilliseconds <= 0) return;
    if (_duration == newDur) return;
    _duration = newDur;
    _durationNotifier.value = newDur;
  }

  void _resetDuration() {
    _duration = Duration.zero;
    _durationNotifier.value = Duration.zero;
  }

  void _log(String msg) {
    debugPrint('🎬 [PlaybackController] $msg');
  }

  // -------------------------------------------------------------- loading ----

  Future<void> open(
      Sermon sermon, {
        MediaKind? preferredKind,
        bool autoplay = true,
        bool resume = true,
      }) async {
    if (_sermon?.id == sermon.id &&
        _kind != null &&
        !(preferredKind != null && preferredKind != _kind)) {
      if (autoplay && !_playing) await play();
      return;
    }

    await _teardownPlayers();
    _sermon = sermon;
    _kind = preferredKind ?? _appState.preferredKind(sermon);
    _error = null;
    _resumeTarget = null;
    _completedNotified = false;
    _ytReadyHandled = false;
    _seekGuard = null;
    _seekTarget = null;
    _updateDuration(Duration(seconds: sermon.durationSeconds));
    _jumpTo(Duration.zero);
    _preparing = true;
    _clearBuffering();
    notifyListeners();

    final saved = _appState.progressFor(sermon.id);
    if (resume && _appState.autoResume && saved != null && saved.isMeaningful) {
      _resumeTarget = Duration(seconds: saved.positionSeconds);
    }

    try {
      final download = _appState.downloadFor(sermon.id, _kind!);
      _resolved = await _appState.mediaResolver.resolve(
        sermon,
        _kind!,
        downloadedPath: download?.localPath,
      );

      if (_kind == MediaKind.video && sermon.hasVideo) {
        await _openVideo(_resolved!, sermon, startAt: _resumeTarget, autoplay: autoplay);
      } else if (sermon.hasAudio) {
        _kind = MediaKind.audio;
        await _openAudio(_resolved!, sermon);
      } else {
        _kind = MediaKind.video;
        await _openVideo(_resolved!, sermon, startAt: _resumeTarget, autoplay: autoplay);
      }

      if (_youtube == null) {
        if (_resumeTarget != null) {
          await seek(_resumeTarget!);
        }
        await setSpeed(_speed);
        _preparing = false;
        _syncClock();
        notifyListeners();
        if (autoplay) await play();
      }
    } catch (e) {
      _log('❌ open() error: $e');
      _preparing = false;
      _clearBuffering();
      _error = _friendlyError(e);
      _syncClock();
      notifyListeners();
    }
  }

  Future<void> _openVideo(
      ResolvedMedia media,
      Sermon sermon, {
        Duration? startAt,
        bool autoplay = true,
      }) async {
    // Case 1: Official YouTube IFrame Player
    if (media.sourceType == PlaybackSourceType.youtubeStream && media.youtubeId != null) {
      _log('▶️ Initializing YoutubePlayerController for videoId="${media.youtubeId}"');
      if (startAt != null && startAt > Duration.zero) {
        _jumpTo(startAt);
      }
      _lastYtReported = Duration.zero;
      _ytReadyHandled = false;
      final ytController = YoutubePlayerController(
        initialVideoId: media.youtubeId!,
        flags: YoutubePlayerFlags(
          autoPlay: autoplay,
          mute: false,
          hideControls: true,
          hideThumbnail: true,
          disableDragSeek: true,
          enableCaption: false,
          loop: false,
          isLive: false,
          forceHD: false, // Never force HD (720p/1080p) on mobile!
          useHybridComposition: kYoutubeUseHybridComposition,
          startAt: startAt?.inSeconds ?? 0,
        ),
      );
      _youtube = ytController;
      ytController.addListener(_onYoutubeTick);
      notifyListeners();
      return;
    }

    // Case 2: Bundled Asset or Server/Offline MP4 via VideoPlayerController
    final VideoPlayerController controller;
    if (media.isAsset && !kIsWeb) {
      controller = VideoPlayerController.asset(
        media.uri,
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: true,
        ),
      );
    } else {
      controller = VideoPlayerController.networkUrl(
        Uri.parse(media.uri),
        httpHeaders: media.headers ?? const {},
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: true,
        ),
      );
    }
    _video = controller;
    _lastVideoReported = Duration.zero;
    await controller.initialize();
    controller.addListener(_onVideoTick);
    if (controller.value.duration.inMilliseconds > 0) {
      _updateDuration(controller.value.duration);
    }
    notifyListeners();
  }

  /// Called automatically if the YouTube embedded player encounters an error
  /// so playback falls back to your server's `video_url` MP4.
  Future<void> fallbackToServerVideo(String reason) async {
    final s = _sermon;
    final fallbackUrl = _resolved?.fallbackServerUri;
    if (s == null || fallbackUrl == null || fallbackUrl.isEmpty) {
      _log('❌ YouTube failed ($reason) and no server fallback URL is available.');
      _error = 'Video unavailable ($reason)';
      _preparing = false;
      _clearBuffering();
      _syncClock();
      notifyListeners();
      return;
    }

    _log('⚠️ YouTube Player failed ($reason) -> FALLING BACK TO SERVER MP4: $fallbackUrl');
    final resumePos = position;
    final yt = _youtube;
    _youtube = null;
    _lastYtReported = Duration.zero;
    if (yt != null) {
      yt.removeListener(_onYoutubeTick);
      yt.dispose();
    }

    _setPlaying(false);
    _stalled = true;
    _preparing = true;
    _clearBuffering();
    _syncClock();
    notifyListeners();

    try {
      _resolved = await _appState.mediaResolver.resolve(
        s,
        MediaKind.video,
        forceServerVideo: true,
      );
      await _openVideo(_resolved!, s, startAt: resumePos, autoplay: true);
      if (resumePos > Duration.zero) {
        await seek(resumePos);
      }
      await setSpeed(_speed);
      _preparing = false;
      _syncClock();
      notifyListeners();
      await play();
    } catch (e) {
      _log('❌ Server MP4 fallback also failed: $e');
      _preparing = false;
      _error = _friendlyError(e);
      _syncClock();
      notifyListeners();
    }
  }

  Future<void> _openAudio(ResolvedMedia media, Sermon sermon) async {
    final player = AudioPlayer();
    _audio = player;
    await player.setReleaseMode(ReleaseMode.stop);
    if (media.isAsset && !kIsWeb) {
      await player.setSource(AssetSource(media.uri.replaceFirst('assets/', '')));
    } else {
      await player.setSource(UrlSource(media.uri));
    }

    _audioDurationSub = player.onDurationChanged.listen((d) {
      if (d.inMilliseconds > 0) {
        _updateDuration(d);
      }
    });
    _audioPositionSub = player.onPositionChanged.listen(_onEngineReport);
    _audioCompleteSub = player.onPlayerComplete.listen((_) {
      _handleCompletion();
    });
    notifyListeners();
  }

  // ------------------------------------------------------------- controls ----

  Future<void> play() async {
    if (_error != null) return;
    if (_youtube != null) {
      _youtube!.play();
    }
    if (_video != null) {
      await _video!.play();
    }
    if (_audio != null) {
      await _audio!.resume();
    }
    if (!_playing) {
      _setPlaying(true);
      _startProgressTicker();
      _syncClock();
      notifyListeners();
    }
  }

  Future<void> pause() async {
    if (_youtube != null) _youtube!.pause();
    if (_video != null) await _video!.pause();
    if (_audio != null) await _audio!.pause();
    if (_playing) {
      _setPlaying(false);
      _syncClock();
      _persistProgress();
      notifyListeners();
    }
  }

  Future<void> toggle() => _playing ? pause() : play();

  Future<void> seek(Duration target) async {
    final maxMs = _duration.inMilliseconds;
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(0, maxMs == 0 ? target.inMilliseconds : maxMs),
    );

    // Freeze the clock on the target until the engine confirms the seek.
    _seekTarget = clamped;
    _seekGuard = Stopwatch()..start();
    _completedNotified = false;
    _syncClock();
    _jumpTo(clamped);

    final yt = _youtube;
    if (yt != null) {
      // The package echoes the seek target back as a fake "position" update;
      // remember it so that echo is not mistaken for a real engine report.
      _lastYtReported = clamped;
      yt.seekTo(clamped);
    }
    if (_video != null) {
      await _video!.seekTo(clamped);
    }
    if (_audio != null) {
      await _audio!.seek(clamped);
    }
  }

  Future<void> skipRelative(int seconds) => seek(position + Duration(seconds: seconds));

  Future<void> setSpeed(double value) async {
    // Re-anchor first so the already elapsed time keeps the old speed.
    if (_clockRunning) _anchorTo(_livePosition);
    _speed = value;
    if (_clockRunning) _scheduleUiTick();
    if (_youtube != null) _youtube!.setPlaybackRate(value);
    if (_video != null) await _video!.setPlaybackSpeed(value);
    if (_audio != null) await _audio!.setPlaybackRate(value);
    notifyListeners();
  }

  Future<void> switchKind(MediaKind kind) async {
    final s = _sermon;
    if (s == null || kind == _kind) return;
    if (!s.supports(kind)) return;
    final resumeAt = position;
    final wasPlaying = _playing;
    await _teardownPlayers(keepSermon: true);
    _kind = kind;
    _preparing = true;
    _clearBuffering();
    _error = null;
    _ytReadyHandled = false;
    _jumpTo(resumeAt);
    notifyListeners();
    try {
      final download = _appState.downloadFor(s.id, kind);
      _resolved = await _appState.mediaResolver.resolve(
        s,
        kind,
        downloadedPath: download?.localPath,
      );
      if (kind == MediaKind.video) {
        await _openVideo(_resolved!, s, startAt: resumeAt, autoplay: wasPlaying);
      } else {
        await _openAudio(_resolved!, s);
      }
      if (_youtube == null) {
        await seek(resumeAt);
        await setSpeed(_speed);
        _preparing = false;
        _syncClock();
        notifyListeners();
        if (wasPlaying) await play();
      }
    } catch (e) {
      _preparing = false;
      _error = _friendlyError(e);
      _syncClock();
      notifyListeners();
    }
  }

  Future<void> startOver() async {
    await seek(Duration.zero);
    _resumeTarget = null;
    if (!_playing) await play();
  }

  Future<void> openNext(Sermon next, {MediaKind? kind}) async {
    await open(next, preferredKind: kind ?? _kind, autoplay: true, resume: true);
  }

  // --------------------------------------------------------- sleep timer ----

  void setSleepTimer(Duration? duration, {bool atEndOfSermon = false}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepAtEndOfSermon = duration == null && atEndOfSermon;
    if (duration == null) {
      _sleepRemaining = null;
      notifyListeners();
      return;
    }
    _sleepRemaining = duration;
    notifyListeners();
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = _sleepRemaining;
      if (remaining == null) {
        timer.cancel();
        return;
      }
      final next = remaining - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        timer.cancel();
        _sleepTimer = null;
        _sleepRemaining = null;
        _sleepAtEndOfSermon = false;
        notifyListeners();
        pause();
      } else {
        _sleepRemaining = next;
        notifyListeners();
      }
    });
  }

  // -------------------------------------------------------------- internal ----

  void _onYoutubeTick() {
    final yt = _youtube;
    if (yt == null) return;
    final val = yt.value;

    if (val.hasError) {
      _log('❌ YouTube error code: ${val.errorCode}');
      fallbackToServerVideo('YouTube Error Code ${val.errorCode}');
      return;
    }

    bool shouldNotifyUiState = false;

    if (val.isReady && !_ytReadyHandled) {
      _ytReadyHandled = true;
      if (_preparing) {
        _preparing = false;
        shouldNotifyUiState = true;
      }
      _log(
        '✅ YouTube player ready! "${val.metaData.title}" '
            '(${val.metaData.duration.inSeconds}s)',
      );
      if (_speed != 1.0) {
        yt.setPlaybackRate(_speed);
      }
    }

    if (val.isPlaying && _preparing) {
      _preparing = false;
      shouldNotifyUiState = true;
    }

    if (_setEngineBuffering(val.playerState == PlayerState.buffering)) {
      shouldNotifyUiState = true;
    }

    if (val.metaData.duration.inMilliseconds > 0) {
      _updateDuration(val.metaData.duration);
    }

    final nowPlaying = val.isPlaying;
    if (nowPlaying != _playing) {
      _setPlaying(nowPlaying);
      if (_playing) _startProgressTicker();
      shouldNotifyUiState = true;
    }

    // Feed real position reports (and only real ones) into the media clock.
    final reported = val.position;
    if (reported != _lastYtReported) {
      _lastYtReported = reported;
      if (reported > Duration.zero) {
        _onEngineReport(reported);
      }
    }

    if (val.playerState == PlayerState.ended && !_completedNotified) {
      _handleCompletion();
      return;
    }

    _syncClock();

    // Only notify for real UI state changes, never for routine position ticks.
    if (shouldNotifyUiState) {
      notifyListeners();
    }
  }

  void _onVideoTick() {
    final controller = _video;
    if (controller == null) return;
    final value = controller.value;
    if (!value.isInitialized) return;

    if (value.duration.inMilliseconds > 0) {
      _updateDuration(value.duration);
    }

    bool shouldNotifyUiState = false;
    if (_setEngineBuffering(value.isBuffering)) {
      shouldNotifyUiState = true;
    }

    final nowPlaying = value.isPlaying;
    if (nowPlaying != _playing) {
      _setPlaying(nowPlaying);
      if (_playing) _startProgressTicker();
      shouldNotifyUiState = true;
    }

    if (value.position != _lastVideoReported) {
      _lastVideoReported = value.position;
      _onEngineReport(value.position);
    }

    if (value.isCompleted && !_completedNotified) {
      _handleCompletion();
      return;
    }

    _syncClock();

    if (shouldNotifyUiState) {
      notifyListeners();
    }
  }

  void _startProgressTicker() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_playing) _persistProgress();
    });
  }

  void _handleCompletion() {
    if (_completedNotified) return;
    _completedNotified = true;
    final s = _sermon;
    final k = _kind;
    if (s != null && k != null) {
      _appState.markCompleted(s.id, k);
    }
    _setPlaying(false);
    _clearBuffering();
    _seekGuard = null;
    _seekTarget = null;
    _syncClock();
    _jumpTo(_duration);
    if (_sleepAtEndOfSermon) {
      _sleepAtEndOfSermon = false;
      _sleepRemaining = null;
      _sleepTimer?.cancel();
    }
    notifyListeners();
  }

  void _persistProgress() {
    final s = _sermon;
    final k = _kind;
    if (s == null || k == null) return;
    final pos = position;
    if (pos.inMilliseconds == 0) return;
    _appState.recordProgress(
      sermonId: s.id,
      positionSeconds: pos.inSeconds,
      durationSeconds: _duration.inSeconds,
      kind: k,
    );
  }

  Future<void> _teardownPlayers({bool keepSermon = false}) async {
    _progressTimer?.cancel();
    _progressTimer = null;
    if (!keepSermon) _persistProgress();

    // Stop the media clock (keeps the current position as the anchor).
    _setPlaying(false);
    _stalled = true;
    _clearBuffering();
    _seekGuard = null;
    _seekTarget = null;
    _syncClock();

    final yt = _youtube;
    _youtube = null;
    _lastYtReported = Duration.zero;
    if (yt != null) {
      yt.removeListener(_onYoutubeTick);
      yt.dispose();
    }

    final video = _video;
    _video = null;
    _lastVideoReported = Duration.zero;
    if (video != null) {
      video.removeListener(_onVideoTick);
      await video.dispose();
    }
    await _audioPositionSub?.cancel();
    await _audioCompleteSub?.cancel();
    await _audioDurationSub?.cancel();
    _audioPositionSub = null;
    _audioCompleteSub = null;
    _audioDurationSub = null;
    final audio = _audio;
    _audio = null;
    if (audio != null) {
      await audio.stop();
      await audio.dispose();
    }
    if (!keepSermon) {
      _sermon = null;
      _kind = null;
      _resetDuration();
      _jumpTo(Duration.zero);
      _resumeTarget = null;
    }
    notifyListeners();
  }

  Future<void> close() async {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepRemaining = null;
    _sleepAtEndOfSermon = false;
    await _teardownPlayers();
  }

  String _friendlyError(Object e) {
    final text = e.toString().toLowerCase();
    if (text.contains('network') || text.contains('load') || text.contains('source')) {
      return 'The media could not be loaded.';
    }
    if (text.contains('codec') || text.contains('format')) {
      return 'This format is not supported on your device.';
    }
    return 'Playback failed. Please try again.';
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _progressTimer?.cancel();
    _uiTimer?.cancel();
    _bufferUiTimer?.cancel();
    _persistProgress();
    _clock.stop();
    _sinceReport.stop();
    _youtube?.removeListener(_onYoutubeTick);
    _video?.removeListener(_onVideoTick);
    _audioPositionSub?.cancel();
    _audioCompleteSub?.cancel();
    _audioDurationSub?.cancel();
    _youtube?.dispose();
    _video?.dispose();
    _audio?.dispose();
    _positionNotifier.dispose();
    _durationNotifier.dispose();
    super.dispose();
  }
}
