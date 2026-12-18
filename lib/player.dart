import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, WidgetsBinding, AppLifecycleState;
import 'app_settings.dart';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'bili_api.dart';
import 'batch_logic.dart';
import 'download_manager.dart';
import 'media_presentation.dart';
import 'models.dart';
import 'playlist_library.dart';

MediaItem notificationItem(MediaItem item, {required bool hidden}) {
  if (!hidden) return item;
  return MediaItem(
    id: item.id,
    title: '音频播放中',
    artist: '善良的up主',
    displayTitle: '音频播放中',
    displaySubtitle: '善良的up主',
    duration: item.duration,
  );
}

// The player UI and lyrics keep the original metadata inside the app.
extension PlayerDisplay on BiliPlayer {
  MediaItem? inAppItem(MediaItem? item) {
    if (item == null || item.album != null || item.displayTitle != '音频播放中') {
      return item;
    }
    final video = tracks.where((v) => v.key == item.id).firstOrNull;
    return video == null
        ? item
        : _original(video).copyWith(duration: item.duration);
  }
}

typedef SleepTimerState = ({bool active, bool afterTrack, Duration remaining});

class BiliPlayer extends BaseAudioHandler with QueueHandler, SeekHandler {
  BiliPlayer(this.api) {
    settings.addListener(_refreshPrivacy);
    AudioService.asyncError.listen((error) {
      lastServiceError =
          RegExp(
            r'[\w]+Exception|[\w]+Error',
          ).firstMatch(error.toString())?.group(0) ??
          error.runtimeType.toString();
    });
    _player.playbackEventStream.listen(
      (_) => _broadcast(),
      onError: (Object error, StackTrace stack) {
        customEvent.add('音频播放失败，请重试或切换下一首');
      },
    );
    // just_audio's playing flag is a separate stream. Its changes must reach
    // the native MediaSession even when no position/processing event follows.
    _player.playingStream.listen((playing) {
      _broadcast();
      _checkpoint?.cancel();
      if (playing) {
        _checkpoint = Timer.periodic(
          const Duration(seconds: 5),
          (_) => _savePosition(),
        );
      } else {
        _savePosition();
      }
    });
    _player.processingStateStream.listen((state) {
      _broadcast();
      if (state == ProcessingState.completed) unawaited(_completed());
    });
  }
  final BiliApi api;
  String? lastServiceError;
  String get engineStatus =>
      '${_player.processingState.name} / playing=${_player.playing}';
  final AudioPlayer _player = AudioPlayer(handleInterruptions: false);
  Timer? _checkpoint;
  Timer? _sleepTick;
  DateTime? _sleepUntil;
  final ValueNotifier<SleepTimerState> sleepTimer = ValueNotifier((
    active: false,
    afterTrack: false,
    remaining: Duration.zero,
  ));

  void setSleepMinutes(int minutes) {
    if (minutes <= 0) {
      cancelSleepTimer();
      return;
    }
    _sleepTick?.cancel();
    _sleepUntil = DateTime.now().add(Duration(minutes: minutes));
    sleepTimer.value = (
      active: true,
      afterTrack: false,
      remaining: Duration(minutes: minutes),
    );
    _sleepTick = Timer.periodic(const Duration(seconds: 1), (_) {
      final until = _sleepUntil;
      if (until == null) return;
      final left = until.difference(DateTime.now());
      if (left <= Duration.zero) {
        cancelSleepTimer();
        unawaited(pause());
        customEvent.add('定时关闭已触发，已暂停播放');
      } else {
        sleepTimer.value = (active: true, afterTrack: false, remaining: left);
      }
    });
  }

  void setSleepAfterTrack() {
    _sleepTick?.cancel();
    _sleepTick = null;
    _sleepUntil = null;
    sleepTimer.value = (
      active: true,
      afterTrack: true,
      remaining: Duration.zero,
    );
  }

  void cancelSleepTimer() {
    _sleepTick?.cancel();
    _sleepTick = null;
    _sleepUntil = null;
    if (sleepTimer.value.active) {
      sleepTimer.value = (
        active: false,
        afterTrack: false,
        remaining: Duration.zero,
      );
    }
  }

  bool _interrupted = false;
  String? _resumeId;
  Duration _startAt = Duration.zero;
  static const _media = MethodChannel('bili/media_status');

  Future<void> _permission() async {
    try {
      await _media.invokeMethod<void>('permission');
    } catch (_) {
      /* Playback remains available without ordinary notifications. */
    }
  }

  Future<void> _savePosition() async {
    final item = mediaItem.value;
    if (!settings.remember ||
        item == null ||
        _failed ||
        _resolving ||
        _player.processingState == ProcessingState.idle) {
      return;
    }
    final ms = _player.processingState == ProcessingState.completed
        ? 0
        : _player.position.inMilliseconds;
    try {
      await settings.prefs.setStringList('resume.v1', [
        item.id,
        '$ms',
        _queueId,
      ]);
    } catch (_) {
      /* A storage error should not interrupt playback. */
    }
  }

  void restoreStartup() {
    if (tracks.isEmpty || mediaItem.value != null) return;
    final target = tracks.indexWhere((v) => v.key == _resumeId);
    if (target >= 0 && settings.remember) {
      index = target;
      mediaItem.add(_item(tracks[target]));
      _broadcast();
    }
    if (settings.autoplay &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      unawaited(play());
    }
  }

  final List<Video> tracks = [];
  Duration _pendingStart = Duration.zero;
  Duration get videoPosition => _resolving
      ? _pendingStart
      : playbackState.value.processingState == AudioProcessingState.idle
      ? _startAt
      : _player.position;
  Duration get currentPosition => _player.position;
  int index = -1;
  int _generation = 0;
  bool _transitioning = false;
  bool _mutatingQueue = false;
  bool _resolving = false;
  bool _wantedPlay = false;
  bool _failed = false;
  String _queueName = '全部音频';
  String _queueId = allAudioId;
  String _resumeQueue = allAudioId;
  bool _hidden = settings.hidesQueue(allAudioId);

  void _refreshPrivacy() {
    if (_hidden == settings.hidesQueue(_queueId)) return;
    final current = mediaItem.value;
    refreshQueue();
    if (current != null && index >= 0 && index < tracks.length) {
      mediaItem.add(_item(tracks[index]).copyWith(duration: current.duration));
    }
  }

  bool shuffle = false;
  AudioServiceRepeatMode repeat = AudioServiceRepeatMode.none;

  Future<void> configure() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    if (settings.remember) {
      try {
        final saved = await settings.prefs.getStringList('resume.v1');
        if (saved != null && saved.length >= 2) {
          _resumeId = saved.first;
          if (saved.length >= 3) _resumeQueue = saved[2];
          _startAt = Duration(
            milliseconds: max(0, int.tryParse(saved[1]) ?? 0),
          );
        }
      } catch (_) {
        /* Invalid checkpoints are ignored. */
      }
    }
    // The handler lives for the entire lifetime of the audio service.
    AppLifecycleListener(onPause: _savePosition, onHide: _savePosition);
    session.becomingNoisyEventStream.listen((_) {
      if (settings.unplug) unawaited(pause());
    });
    session.interruptionEventStream.listen((event) {
      if (event.type == AudioInterruptionType.duck) return;
      if (event.begin) {
        if (_wantedPlay || _player.playing) {
          unawaited(pause());
          _interrupted = event.type == AudioInterruptionType.pause;
        }
      } else if (_interrupted) {
        _interrupted = false;
        if (event.type == AudioInterruptionType.pause) unawaited(play());
      }
    });
  }

  MediaItem _item(Video video) =>
      notificationItem(_original(video), hidden: _hidden);

  MediaItem _original(Video video) => MediaItem(
    id: video.key,
    title: video.label,
    artist: video.owner,
    album: _queueName,
    duration: mediaDuration(video.durationSeconds),
    artUri: mediaArtworkUri(video.cover),
    artHeaders: const {'Referer': 'https://www.bilibili.com/'},
    displayTitle: mediaLine(video.label),
    displaySubtitle: mediaLine(video.owner).isEmpty
        ? _queueName
        : mediaLine(video.owner),
  );

  void refreshQueue() {
    _hidden = settings.hidesQueue(_queueId);
    queueTitle.add(_hidden ? '音频播放中' : _queueName);
    queue.add(tracks.map(_item).toList());
  }

  /// Start playback from a snapshot of a library view. Moving tracks between
  /// groups later must not change this queue or interrupt its current track.
  Future<void> playTracks(
    List<Video> source,
    int target, {
    String? title,
    String? queueId,
    Duration? position,
    bool autoplay = true,
  }) async {
    if (_mutatingQueue || target < 0 || target >= source.length) return;
    final snapshot = List<Video>.of(source);
    if (queueId != null) _queueId = queueId;
    if (title != null) _queueName = title;
    tracks
      ..clear()
      ..addAll(snapshot);
    refreshQueue();
    await playAt(target, position: position, autoplay: autoplay);
  }

  void prepareQueueIfIdle(List<Video> source, {PlaylistLibrary? startup}) {
    if (_mutatingQueue || index >= 0 || mediaItem.value != null) return;
    _queueId = allAudioId;
    _queueName = '全部音频';
    if (startup != null && _resumeQueue != allAudioId && _resumeId != null) {
      final single =
          _resumeQueue == offlineQueueId || _resumeQueue == videoQueueId;
      final restored = single
          ? source.where((v) => v.key == _resumeId).toList()
          : startup.inGroup(_resumeQueue);
      if (restored.any((v) => v.key == _resumeId)) {
        _queueId = _resumeQueue;
        _queueName = builtInQueues[_queueId] ?? startup.name(_queueId);
        source = restored;
      } else if (settings.hidesQueue(_resumeQueue)) {
        // Never auto-resume a removed private group under a public identity.
        _resumeId = null;
        _startAt = Duration.zero;
      }
    }
    tracks
      ..clear()
      ..addAll(source);
    refreshQueue();
    _broadcast();
  }

  Future<void> removeTracks(Set<String> keys) async {
    if (_mutatingQueue || keys.isEmpty) return;
    _mutatingQueue = true;
    try {
      final removal = removeFromQueue(tracks, index, keys);
      index = removal.index;
      tracks
        ..clear()
        ..addAll(removal.remaining);
      if (removal.removedCurrent) {
        await stop();
      }
      refreshQueue();
      _broadcast();
    } finally {
      _mutatingQueue = false;
    }
  }

  void _broadcast() {
    final presentation = MediaPresentation.resolve(
      hasItem: mediaItem.value != null && index >= 0 && index < tracks.length,
      resolving: _resolving,
      playRequested: _wantedPlay,
      failed: _failed,
      enginePhase: const {
        ProcessingState.idle: MediaPhase.idle,
        ProcessingState.loading: MediaPhase.loading,
        ProcessingState.buffering: MediaPhase.buffering,
        ProcessingState.ready: MediaPhase.ready,
        ProcessingState.completed: MediaPhase.completed,
      }[_player.processingState]!,
      enginePlaying: _player.playing,
    );
    final starting =
        presentation.phase == MediaPhase.loading ||
        presentation.phase == MediaPhase.idle;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          presentation.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: {
          MediaAction.stop,
          if (mediaItem.value?.duration != null && !starting && !_failed) ...{
            MediaAction.seek,
            MediaAction.seekForward,
            MediaAction.seekBackward,
          },
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          MediaPhase.idle: AudioProcessingState.idle,
          MediaPhase.loading: AudioProcessingState.loading,
          MediaPhase.buffering: AudioProcessingState.buffering,
          MediaPhase.ready: AudioProcessingState.ready,
          MediaPhase.completed: AudioProcessingState.completed,
          MediaPhase.error: AudioProcessingState.error,
        }[presentation.phase]!,
        playing: presentation.playing,
        updatePosition:
            presentation.phase == MediaPhase.idle &&
                mediaItem.value?.id == _resumeId &&
                settings.remember
            ? _startAt
            : _resolving
            ? _pendingStart
            : starting
            ? Duration.zero
            : _player.position,
        bufferedPosition: starting ? Duration.zero : _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: index < 0 ? null : index,
        errorCode: _failed ? 1 : null,
        errorMessage: _failed ? '音频加载失败，请重试' : null,
        repeatMode: repeat,
        shuffleMode: shuffle
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
  }

  Future<void> playAt(
    int target, {
    Duration? position,
    bool autoplay = true,
  }) async {
    if (_mutatingQueue || target < 0 || target >= tracks.length) return;
    final generation = ++_generation;
    final video = tracks[target];
    _interrupted = false;
    if (autoplay) {
      unawaited(_permission());
    }
    final resume =
        position ??
        (settings.remember &&
                video.key == _resumeId &&
                (video.durationSeconds <= 0 ||
                    _startAt.inSeconds < video.durationSeconds)
            ? _startAt
            : Duration.zero);
    _pendingStart = resume;
    index = target;
    _resolving = true;
    _wantedPlay = autoplay;
    _failed = false;
    mediaItem.add(_item(video));
    _broadcast();
    try {
      await _player.pause();
      if (generation != _generation) return;
      final localPath = downloadManager.findAudioPath(video.key);
      final AudioSource audioSource;
      if (localPath != null) {
        audioSource = AudioSource.file(localPath);
      } else {
        // A stream URL is resolved on each track change; it is never persisted.
        final url = await api.audio(video);
        if (generation != _generation) return;
        audioSource = AudioSource.uri(
          url,
          headers: {
            'Referer': 'https://www.bilibili.com/',
            'User-Agent': 'Mozilla/5.0',
          },
        );
      }
      final duration = await _player.setAudioSource(
        audioSource,
        initialPosition: resume,
      );
      if (generation != _generation) return;
      _resumeId = null;
      mediaItem.add(
        _item(video).copyWith(
          duration: mediaDuration(video.durationSeconds, resolved: duration),
        ),
      );
      _resolving = false;
      unawaited(_savePosition());
      if (_wantedPlay) _startEngine(generation);
      _broadcast();
    } catch (e) {
      if (generation != _generation) return;
      _resolving = false;
      _failed = true;
      _wantedPlay = false;
      await _player.pause();
      if (generation != _generation) return;
      await _player.stop();
      if (generation != _generation) return;
      _broadcast();
      customEvent.add(e is BiliException ? e.message : '音频加载失败，请检查网络后重试');
    }
  }

  void _startEngine(int generation) {
    unawaited(
      _player.play().catchError((Object e) {
        if (generation != _generation) return;
        _failed = true;
        _wantedPlay = false;
        _broadcast();
        customEvent.add('播放中断，请点击播放重试');
      }),
    );
  }

  Future<void> _completed() async {
    if (_transitioning ||
        _resolving ||
        _mutatingQueue ||
        mediaItem.value == null) {
      return;
    }
    _transitioning = true;
    try {
      if (sleepTimer.value.afterTrack) {
        cancelSleepTimer();
        await pause();
        customEvent.add('当前曲目播完，已定时暂停');
      } else if (repeat == AudioServiceRepeatMode.one) {
        await playAt(index);
      } else if (shuffle ||
          index + 1 < tracks.length ||
          repeat == AudioServiceRepeatMode.all) {
        await skipToNext();
      } else {
        await pause();
      }
    } finally {
      _transitioning = false;
    }
  }

  @override
  Future<void> play() async {
    if (_mutatingQueue || tracks.isEmpty) return;
    _wantedPlay = true;
    if (_resolving) {
      _broadcast();
      return;
    }
    if (index < 0 ||
        _player.processingState == ProcessingState.idle ||
        _player.processingState == ProcessingState.completed ||
        playbackState.value.processingState == AudioProcessingState.error) {
      await playAt(index < 0 ? 0 : index);
    } else {
      _startEngine(_generation);
      _broadcast();
    }
  }

  @override
  Future<void> pause() async {
    _interrupted = false;
    _wantedPlay = false;
    await _player.pause();
    _broadcast();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_resolving || _failed || mediaItem.value == null) return;
    final max = mediaItem.value?.duration;
    final target = position < Duration.zero
        ? Duration.zero
        : max != null && position > max
        ? max
        : position;
    if (_player.processingState == ProcessingState.idle &&
        mediaItem.value?.id == _resumeId) {
      _startAt = target;
      _broadcast();
      if (settings.remember) {
        try {
          await settings.prefs.setStringList('resume.v1', [
            mediaItem.value!.id,
            '${target.inMilliseconds}',
            _queueId,
          ]);
        } catch (_) {
          /* Keep the in-memory seek position. */
        }
      }
      return;
    }
    await _player.seek(target);
    unawaited(_savePosition());
    _broadcast();
  }

  @override
  Future<void> skipToQueueItem(int index) => playAt(index);
  @override
  Future<void> skipToNext() async {
    if (tracks.isEmpty) return;
    final next = shuffle && tracks.length > 1
        ? (index + 1 + Random().nextInt(tracks.length - 1)) % tracks.length
        : (index + 1) % tracks.length;
    await playAt(next);
  }

  @override
  Future<void> skipToPrevious() async {
    if (tracks.isNotEmpty) {
      await playAt(index < 0 ? 0 : (index - 1 + tracks.length) % tracks.length);
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    repeat = repeatMode;
    _broadcast();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    shuffle = shuffleMode != AudioServiceShuffleMode.none;
    _broadcast();
  }

  @override
  Future<void> stop() async {
    ++_generation;
    _interrupted = false;
    _resumeId = null;
    _checkpoint?.cancel();
    cancelSleepTimer();
    _resolving = false;
    _wantedPlay = false;
    _failed = false;
    index = -1;
    mediaItem.add(null);
    await _player.pause();
    await _player.stop();
    await super.stop();
    _broadcast();
  }
}
