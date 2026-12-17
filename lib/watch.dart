import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'app_settings.dart';
import 'bili_api.dart';
import 'comments.dart';
import 'comment_pictures.dart';
import 'danmaku.dart';
import 'community_data.dart';
import 'discover.dart';
import 'download_manager.dart';
import 'downloads_page.dart';
import 'local_history.dart';
import 'models.dart';
import 'player.dart';
import 'ui_components.dart';

import 'portrait_feed.dart';
import 'portrait_profile.dart';
import 'portrait_signals.dart';
import 'portrait_profile_sheet.dart';
import 'video_progress.dart';
part 'creator_page.dart';
part 'portrait_actions.dart';
part 'portrait_controls.dart';

typedef Transfer = ({Video video, Duration position, bool playing});

class Watch extends StatefulWidget {
  const Watch({
    super.key,
    required this.api,
    required this.player,
    required this.video,
    required this.add,
    this.remove,
    required this.saved,
    this.resume,
    this.feed,
    this.entry = FeedEntry.home,
    this.query = "",
    this.initialPage = 0,
    this.startPortrait = false,
    this.onFavorites,
  });
  final BiliApi api;
  final BiliPlayer player;
  final Video video;
  final Transfer? resume;
  final List<Video>? feed;
  final FeedEntry entry;
  final String query;
  final int initialPage;
  final bool startPortrait;
  final VoidCallback? onFavorites;
  final Future<void> Function(Video) add;
  final Future<void> Function(Video)? remove;
  final bool Function(Video) saved;
  @override
  State<Watch> createState() => _WatchState();
}

class _WatchState extends State<Watch>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  WatchInfo? info;
  bool portrait = false, expanded = false, fast = false, navigating = false;
  double dragDistance = 0;
  final ValueNotifier<Offset> swipeOffset = ValueNotifier(Offset.zero);
  final ValueNotifier<({int ms, int duration})> progressNotifier =
      ValueNotifier((ms: 0, duration: 0));
  late final AnimationController swipeAnim;
  Offset _swipeFrom = Offset.zero, _swipeTo = Offset.zero;
  void stopSwipeAnim() {
    if (swipeAnim.isAnimating) swipeAnim.stop();
  }

  void animateSwipeTo(Offset target, {Offset? from}) {
    final start = from ?? swipeOffset.value;
    if (start == target) {
      stopSwipeAnim();
      swipeOffset.value = target;
      return;
    }
    _swipeFrom = start;
    _swipeTo = target;
    swipeOffset.value = start;
    swipeAnim.forward(from: 0);
  }

  static const _textureChannel = MethodChannel('bili/video_texture');
  int? textureSessionId;
  int? textureId;
  double videoRatio = 16 / 9;
  bool textureUnsupported = false;
  bool creatingTexture = false;

  Future<void> ensureTextureSession() async {
    if (textureUnsupported ||
        creatingTexture ||
        textureSessionId != null ||
        leaving ||
        !mounted ||
        suspended) {
      return;
    }
    creatingTexture = true;
    try {
      final res = await _textureChannel
          .invokeMapMethod<String, dynamic>('create')
          .timeout(const Duration(milliseconds: 1000), onTimeout: () => null);
      if (res == null || res['id'] == null || res['textureId'] == null) {
        textureUnsupported = true;
        if (mounted) setState(() {});
        return;
      }
      final id = (res['id'] as num).toInt();
      final tid = (res['textureId'] as num).toInt();
      final ratio = (res['ratio'] as num?)?.toDouble() ?? (16 / 9);
      if (!mounted || leaving || suspended) {
        unawaited(_textureChannel.invokeMethod<void>('dispose', id));
        return;
      }
      setState(() {
        textureSessionId = id;
        textureId = tid;
        if (ratio > 0) videoRatio = ratio;
        channel = MethodChannel('bili/video/$id');
      });
      await load();
    } catch (_) {
      textureUnsupported = true;
      if (mounted) setState(() {});
    } finally {
      creatingTexture = false;
    }
  }

  void disposeTextureSession() {
    final id = textureSessionId;
    textureSessionId = null;
    textureId = null;
    if (id != null) {
      unawaited(
        _textureChannel
            .invokeMethod<void>('dispose', id)
            .catchError((_) {}),
      );
    }
  }

  PortraitFeed? flow;
  AuthorFeed? author;
  Future<bool>? locating;
  FolderMembership? membership;
  int navigationId = 0, favoriteId = 0, prefetchToken = 0;
  final playClock = Stopwatch()..start();
  WatchMeter meter = WatchMeter();
  double? explicitScore;
  double warmedScore = 0;
  bool retryAddress = false;
  String? loadedKey;
  Video? nextPreviewVideo;
  final Map<String, Future<WatchInfo>> detailQueue = {};
  final Map<String, ({int quality, int time, StreamPair urls})>
  prefetchedStreams = {};
  bool get immersive => full || portrait;
  late final dm = Danmaku(widget.api);
  Discussion? discussion;
  late final TabController detailTabs;
  bool get showComments => detailTabs.index == 1;
  bool settingsOpen = false, side = false;
  void redraw() {
    if (mounted) {
      setState(() {});
    }
  }

  void closePanel() {
    setState(() {
      settingsOpen = false;
      side = false;
    });
  }

  void showChat() {
    if (discussion != null &&
        discussion!.main.rows.isEmpty &&
        !discussion!.main.loading &&
        info != null &&
        info!.aid > 0) {
      discussion!.load();
    }
    setState(() {
      settingsOpen = false;
      if (immersive) {
        side = true;
      } else {
        detailTabs.animateTo(1);
      }
    });
  }

  void configure() {
    if (!dm.enabled) {
      dm.toggle();
    }
    setState(() {
      side = false;
      settingsOpen = true;
    });
  }

  void jump(int value) {
    if (busy) {
      return;
    }
    final total = duration > 0
        ? duration
        : (selected?.durationSeconds ?? 0) * 1000;
    if (total > 0 && value >= total) {
      notice(context, '时间超出当前分 P');
      return;
    }
    if (urls == null) {
      start(value, true);
    } else {
      command('seek', value);
    }
  }

  Future<void> send() async {
    if (busy || navigating || selected == null) {
      return;
    }
    final part = selected!.cid!;
    final resume = playing;
    if (resume) {
      await command('pause');
    }
    if (!mounted) {
      return;
    }
    final at = ms;
    final posted = await compose(context, '发送弹幕 · ${formatTime(at ~/ 1000)}', (
      s,
    ) async {
      await widget.api.sendBullet(info!.aid, part, at, s);
      if (!mounted || part != selected?.cid) {
        return;
      }
      if (!dm.enabled) {
        dm.toggle();
      }
      dm.sent.add(Bullet(at, s));
      dm.changed();
    }, limit: 80);
    if (!mounted || part != selected?.cid) {
      return;
    }
    if (posted) {
      notice(context, '弹幕已提交');
    }
    if (resume && foreground) {
      command('play');
    }
  }

  void back() {
    if (settingsOpen) {
      closePanel();
    } else if ((immersive ? side : showComments) && discussion?.root != null) {
      discussion!.back();
    } else if (side) {
      closePanel();
    } else if (portrait && author != null) {
      exitAuthor();
    } else if (portrait) {
      if (widget.startPortrait) {
        Navigator.pop(context);
      } else if (busy || navigating) {
        Navigator.pop(context);
      } else {
        togglePortrait();
      }
    } else if (full) {
      toggleFull();
    } else if (showComments) {
      detailTabs.animateTo(0);
    } else {
      Navigator.maybePop(context);
    }
  }

  Video? selected;
  String? error, streamError;
  bool full = false,
      busy = false,
      leaving = false,
      saving = false,
      foreground = true;
  MethodChannel? channel;
  StreamPair? urls;
  Timer? timer;
  StreamSubscription<bool>? audio;
  bool playing = false, buffering = false, controls = true;
  int ms = 0, duration = 0;
  bool watchRecorded = false;
  double? dragging;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    detailTabs = TabController(length: 2, vsync: this)..addListener(redraw);
    swipeAnim =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 180),
        )..addListener(() {
          final t = Curves.easeOutCubic.transform(swipeAnim.value);
          swipeOffset.value = Offset.lerp(_swipeFrom, _swipeTo, t)!;
        });
    portrait = widget.startPortrait;
    if (portrait) {
      orientPortrait(true);
    }
    dm.addListener(redraw);
    dm.restore();
    WidgetsBinding.instance.addObserver(this);
    audio = widget.player.playbackState.map((s) => s.playing).distinct().listen(
      (active) {
        if (active && channel != null) {
          command('pause');
        }
      },
    );
    details();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      meter.interrupt();
      boost(false);
    } else if ((playing || buffering) && !leaving) {
      command('snapshot');
    }
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        !settings.backgroundPlay) {
      command('pause');
    }
  }

  @override
  void dispose() {
    recordCurrentWatch();
    WidgetsBinding.instance.removeObserver(this);
    audio?.cancel();
    detailTabs.dispose();
    swipeAnim.dispose();
    swipeOffset.dispose();
    progressNotifier.dispose();
    disposeTextureSession();
    dm.dispose();
    discussion?.dispose();
    timer?.cancel();
    if (portrait) {
      orientPortrait(false);
    }
    if (full) {
      system(false);
    }
    super.dispose();
  }

  void system(bool enabled) {
    SystemChrome.setEnabledSystemUIMode(
      enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    SystemChrome.setPreferredOrientations(
      enabled
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [],
    );
  }

  void toggleFull() {
    setState(() {
      full = !full;
      side = false;
      settingsOpen = false;
    });
    system(full);
  }

  Future<void> details() async {
    setState(() => error = null);
    try {
      final result = await widget.api.detail(widget.video);
      if (!mounted) {
        return;
      }
      final resume = widget.resume;
      final savedPos = resume == null && !portrait && settings.remember
          ? await videoProgress.read(widget.video.bvid)
          : null;
      if (!mounted) return;
      final preferredCid = widget.video.cid ?? savedPos?.cid;
      final part = result.parts.firstWhere(
        (v) => v.cid == preferredCid,
        orElse: () {
          if (widget.resume != null) {
            throw const BiliException('原分 P 已不可用');
          }
          return result.parts.first;
        },
      );
      setState(() {
        info = result;
        discussion = Discussion(widget.api, result)..addListener(redraw);
        selected = part;
      });
      if (!portrait && result.aid != 0) {
        discussion!.load();
      }
      if (!portrait) {
        loadRelated();
      }
      if (portrait) {
        flow = PortraitFeed(
          widget.api,
          widget.feed ?? [],
          widget.initialPage,
          part,
          entry: widget.entry,
          query: widget.query,
        );
        updateFavorite();
        await start(0, true);
      } else {
        final startMs =
            resume?.position.inMilliseconds ??
            (savedPos != null && savedPos.cid == part.cid ? savedPos.ms : 0);
        if (resume == null && startMs >= 5000 && mounted) {
          notice(context, '已从 ${formatTime(startMs ~/ 1000)} 续播');
        }
        await start(startMs, resume?.playing ?? true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = videoError(e));
      }
    }
  }

  Future<void> start(int at, bool play, {StreamPair? preloaded}) async {
    final current = selected;
    if (current == null || busy || leaving) {
      return;
    }
    final token = ++generation;
    meter.interrupt();
    timer?.cancel();
    final hotSwap = preloaded != null && channel != null && portrait;
    if (hotSwap) {
      streamError = null;
      ms = at;
      duration = current.durationSeconds * 1000;
      progressNotifier.value = (ms: ms, duration: duration);
      playing = play;
      loadedKey = current.key;
      urls = preloaded;
      buffering = false;
      busy = false;
    } else {
      setState(() {
        busy = true;
        streamError = null;
        ms = at;
        duration = current.durationSeconds * 1000;
        progressNotifier.value = (ms: ms, duration: duration);
        playing = play;
        controls = true;
      });
    }
    try {
      final pair =
          preloaded ??
          downloadManager.findVideoPair(current.key) ??
          await widget.api.streams(current, qn: settings.videoQuality);
      if (!mounted || leaving || token != generation) {
        return;
      }
      if (widget.player.playbackState.value.playing) {
        await widget.player.pause();
        if (!mounted || leaving || token != generation) {
          return;
        }
      }
      if (!hotSwap) {
        setState(() {
          loadedKey = current.key;
          urls = pair;
          buffering = true;
        });
      }
      unawaited(localHistory.record(current));
      if (channel != null) {
        await load();
      } else if (!textureUnsupported && !suspended) {
        unawaited(ensureTextureSession());
      }
      if (portrait && author == null) {
        unawaited(prefetchNext());
      }
    } catch (e) {
      if (mounted && token == generation) {
        setState(() {
          busy = false;
          streamError = videoError(e);
        });
      }
    }
  }

  Future<void> load() async {
    final source = urls;
    if (source == null || leaving || !mounted) {
      return;
    }
    final token = generation;
    await command('load', {
      'video': source.video.toString(),
      'audio': source.audio.toString(),
      'ms': ms,
      'play': playing && (foreground || settings.backgroundPlay),
    });
    if (!mounted || token != generation || leaving) {
      return;
    }
    if (busy) {
      setState(() => busy = false);
    }
    if (portrait && author == null) {
      final next = nextPreviewVideo;
      final warm = next != null ? prefetchedStreams[next.key] : null;
      if (warm != null &&
          warm.quality == settings.videoQuality &&
          playClock.elapsedMilliseconds - warm.time < 120000) {
        unawaited(
          channel?.invokeMethod<void>('warm', {
            'video': warm.urls.video.toString(),
            'audio': warm.urls.audio.toString(),
          }),
        );
      }
    }
    timer?.cancel();
    timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (foreground && (playing || buffering) && !leaving) {
        command('snapshot');
      }
    });
  }

  Future<void> command(String method, [Object? args]) async {
    final c = channel;
    if (c == null || leaving) {
      return;
    }
    final token = generation;
    try {
      if (method == 'play' && meter.ended) meter.replay = true;
      if (method == 'seek' || method == 'load' || method == 'pause') {
        meter.interrupt();
      }
      if (method == 'play') {
        await widget.player.pause();
      }
      if (!mounted ||
          token != generation ||
          leaving ||
          (method == "play" && !foreground && !settings.backgroundPlay)) {
        return;
      }
      final s = await c.invokeMapMethod<String, dynamic>(method, args);
      if (!mounted || token != generation || s == null || leaving) {
        return;
      }
      if ((s['error'] == 'ERROR_CODE_IO_BAD_HTTP_STATUS' ||
              s['error'] == 'ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT') &&
          !retryAddress &&
          foreground) {
        retryAddress = true;
        busy = false;
        await start(ms, playing);
        return;
      }
      meter.sample(
        s['ms'],
        playClock.elapsedMilliseconds,
        active:
            foreground &&
            !navigating &&
            (s['active'] ?? (s['play'] && !s['loading'])),
        fast: fast,
        finished: s['ended'] == true,
      );
      if (portrait &&
          foreground &&
          author == null &&
          !navigating &&
          explicitScore == null &&
          !leaving) {
        final signal = watchScore(
          meter.elapsed,
          meter.coverage,
          duration,
          replay: meter.replay,
        );
        if (signal > warmedScore) {
          warmedScore = signal;
          unawaited(prefetchNext());
        }
      }
      final nextMs = s['ms'] as int;
      final rawDuration = s['duration'] as int;
      final nextDuration = rawDuration > 0 ? rawDuration : duration;
      final nextPlay = s['play'] as bool;
      final nextBuffering = s['loading'] as bool;
      final nextTextureId = (s['textureId'] as num?)?.toInt();
      final nextRatio = (s['ratio'] as num?)?.toDouble();
      final hasError = s['error'] != null;

      ms = nextMs;
      duration = nextDuration;
      progressNotifier.value = (ms: ms, duration: duration);
      if (info != null && selected != null) {
        dm.sync(info!.aid, selected!.cid!, ms, duration);
      }

      final stateChanged =
          nextPlay != playing ||
          nextBuffering != buffering ||
          (nextTextureId != null && nextTextureId != textureId) ||
          (nextRatio != null &&
              nextRatio > 0 &&
              (nextRatio - videoRatio).abs() > 0.01) ||
          hasError ||
          (!nextPlay && !controls);
      if (stateChanged) {
        setState(() {
          playing = nextPlay;
          buffering = nextBuffering;
          if (nextTextureId != null) textureId = nextTextureId;
          if (nextRatio != null && nextRatio > 0) videoRatio = nextRatio;
          if (!playing) {
            controls = true;
          }
          if (hasError) {
            fail('视频播放失败 · ${s['error']}');
          }
        });
      }
    } catch (_) {
      if (mounted && token == generation) {
        setState(() => fail('视频组件无法启动'));
      }
    }
  }

  void fail(String message) {
    timer?.cancel();
    streamError = message;
    busy = false;
    buffering = false;
  }

  Future<void> listen() async {
    if (busy || navigating || leaving || selected == null) {
      return;
    }
    leaving = true;
    timer?.cancel();
    var at = ms;
    var play = urls == null && streamError == null ? true : playing;
    try {
      final state = streamError != null
          ? null
          : await channel?.invokeMapMethod<String, dynamic>('transfer');
      if (state != null) {
        at = state['ms'];
        play = state['play'];
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          leaving = false;
          fail('无法暂停视频，请重试');
        });
      }
      return;
    }
    if (mounted) {
      reward(4);
      Navigator.pop<Transfer>(context, (
        video: selected!,
        position: Duration(milliseconds: at),
        playing: play,
      ));
    }
  }

  Future<void> chooseQuality() async {
    if (busy || navigating || leaving || selected == null) return;
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text(
                '画质选择',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            for (final q in AppSettings.qualities)
              ListTile(
                title: Text(q.$2),
                selected: settings.videoQuality == q.$1,
                trailing: settings.videoQuality == q.$1
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, q.$1),
              ),
          ],
        ),
      ),
    );
    if (picked == null || picked == settings.videoQuality || !mounted) return;
    settings.videoQuality = picked;
    unawaited(settings.save());
    redraw();
    if (urls != null) {
      await start(ms, playing);
    }
  }

  Future<void> choose(Video part) async {
    if (busy || selected == part || leaving || saving) {
      return;
    }
    final started = urls != null;
    final wasPlaying = playing;
    if (started) {
      await command('pause');
    }
    if (!mounted) {
      return;
    }
    if (started) recordCurrentWatch();
    resetObservation();
    setState(() {
      selected = part;
      ms = 0;
      streamError = null;
    });
    if (started) {
      await start(0, wasPlaying);
    }
  }

  Future<void> removeSaved() async {
    final remover = widget.remove;
    if (remover == null || saving || busy || navigating || selected == null) {
      return;
    }
    setState(() => saving = true);
    try {
      await remover(selected!);
      if (mounted) {
        notice(context, '已从播放列表移除');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('移除失败，请重试')));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> save() async {
    if (saving || busy || navigating) {
      return;
    }
    setState(() => saving = true);
    try {
      await widget.add(selected!);
      reward(6);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Widget action(String label, IconData icon, VoidCallback fn) => SizedBox(
    width: 41,
    child: IconButton(
      tooltip: label,
      color: Colors.white,
      padding: EdgeInsets.zero,
      onPressed: busy ? null : fn,
      icon: Icon(icon, size: 21),
    ),
  );
  Widget surface() {
    if (info != null && selected != null) {
      dm.sync(info!.aid, selected!.cid!, ms, duration);
    }
    final v = selected ?? widget.video;
    final stage = ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (urls == null || suspended)
            Artwork(
              v.cover,
              width: double.infinity,
              height: double.infinity,
              radius: 0,
            )
          else if (textureId != null)
            Center(
              child: AspectRatio(
                aspectRatio: videoRatio,
                child: Texture(
                  key: ValueKey(textureId),
                  textureId: textureId!,
                  filterQuality: FilterQuality.low,
                ),
              ),
            )
          else if (textureUnsupported)
            AndroidView(
              viewType: 'bili/video',
              onPlatformViewCreated: (id) {
                if (!mounted) {
                  return;
                }
                channel = MethodChannel('bili/video/$id');
                load();
              },
            )
          else
            Center(
              child: AspectRatio(
                aspectRatio: videoRatio,
                child: Artwork(
                  v.cover,
                  width: double.infinity,
                  height: double.infinity,
                  radius: 0,
                ),
              ),
            ),
          if (portrait && busy && urls != null)
            IgnorePointer(
              child: ColoredBox(
                color: Colors.black,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Artwork(
                      v.cover,
                      width: double.infinity,
                      height: double.infinity,
                      radius: 0,
                    ),
                  ),
                ),
              ),
            ),
          if (streamError != null)
            ColoredBox(
              color: Colors.black87,
              child: Center(
                child: TextButton(
                  onPressed: () => start(ms, playing),
                  child: Text(
                    '$streamError\n点击重试',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            )
          else if (urls == null && selected != null && !busy)
            Center(
              child: IconButton.filled(
                onPressed: () => start(0, true),
                tooltip: '播放视频',
                icon: const Icon(Icons.play_arrow_rounded, size: 42),
              ),
            )
          else if (urls != null) ...[
            touchSurface(),
            if (dm.enabled)
              Positioned.fill(
                bottom: controls ? 64 : 0,
                child: ValueListenableBuilder<({int ms, int duration})>(
                  valueListenable: progressNotifier,
                  builder: (_, p, _) => BulletLayer(
                    dm,
                    p.ms,
                    playing && !buffering && dragging == null,
                    fast: fast,
                  ),
                ),
              ),
            if (portrait && controls) ...overlay(v),
            if (controls) ...[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 66,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 3,
                        right: 3,
                        top: 0,
                        height: 42,
                        child: Row(
                          children: [
                            action(
                              playing ? '暂停' : '播放',
                              playing ? Icons.pause : Icons.play_arrow,
                              () => command(playing ? 'pause' : 'play'),
                            ),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child:
                                      ValueListenableBuilder<
                                        ({int ms, int duration})
                                      >(
                                        valueListenable: progressNotifier,
                                        builder: (_, p, _) => Text(
                                          '${formatTime((dragging?.round() ?? p.ms) ~/ 1000)} / ${formatTime(p.duration ~/ 1000)}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                ),
                              ),
                            ),
                            if (portrait ||
                                full && MediaQuery.sizeOf(context).width > 560)
                              TextButton(
                                onPressed: send,
                                style: TextButton.styleFrom(
                                  backgroundColor: Colors.white24,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('  发条弹幕…  '),
                              ),
                            if (full)
                              action(
                                '评论区',
                                Icons.chat_bubble_outline,
                                showChat,
                              ),
                            Tooltip(
                              message: '切换画质',
                              child: InkWell(
                                onTap: chooseQuality,
                                child: SizedBox(
                                  height: 42,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Center(
                                      child: Text(
                                        AppSettings.qualityLabel(
                                          settings.videoQuality,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Tooltip(
                              message: dm.enabled ? '关闭弹幕' : '开启弹幕',
                              child: InkWell(
                                onTap: dm.toggle,
                                child: SizedBox(
                                  width: 40,
                                  height: 42,
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: dm.enabled
                                            ? const Color(0xffffd8e8)
                                            : Colors.black38,
                                        border: Border.all(color: Colors.white),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '弹',
                                        style: TextStyle(
                                          color: dm.enabled
                                              ? const Color(0xff80234d)
                                              : Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          decoration: dm.enabled
                                              ? null
                                              : TextDecoration.lineThrough,
                                          decorationColor: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            action('弹幕设置', Icons.tune, configure),
                            action(
                              full ? '退出全屏' : '全屏',
                              full ? Icons.fullscreen_exit : Icons.fullscreen,
                              portrait ? portraitToFullscreen : toggleFull,
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 0,
                        height: 28,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12,
                            ),
                            inactiveTrackColor: Colors.white38,
                          ),
                          child: ValueListenableBuilder<({int ms, int duration})>(
                            valueListenable: progressNotifier,
                            builder: (_, p, _) {
                              final limit = math.max(1, p.duration).toDouble();
                              return Slider(
                                key: const Key('video-progress'),
                                value: (dragging ?? p.ms.toDouble()).clamp(
                                  0,
                                  limit,
                                ),
                                max: limit,
                                onChanged: (n) => setState(() => dragging = n),
                                onChangeEnd: (n) {
                                  setState(() {
                                    ms = n.round();
                                    dragging = null;
                                    progressNotifier.value = (
                                      ms: ms,
                                      duration: duration,
                                    );
                                  });
                                  command('seek', ms);
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (full)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 48,
                  child: ColoredBox(
                    color: Colors.black38,
                    child: Row(
                      children: [
                        action('返回', Icons.arrow_back, toggleFull),
                        Expanded(
                          child: Text(
                            v.label,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        action('发弹幕', Icons.edit_outlined, send),
                        action('只听音频', Icons.headphones, listen),
                      ],
                    ),
                  ),
                ),
              if (dm.enabled && dm.failed.contains(dm.segment))
                Positioned(
                  left: 8,
                  bottom: 68,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      dm.failed.clear();
                      dm.changed();
                    },
                    child: const Text('弹幕加载失败 · 重试'),
                  ),
                ),
            ],
          ],
          if (fast)
            const Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(child: Chip(label: Text('2× 加速中'))),
              ),
            ),
          if (navigating && !busy)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
          if (portrait && streamError != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragStart: (_) => dragDistance = 0,
                onVerticalDragUpdate: (d) =>
                    dragDistance += d.primaryDelta ?? 0,
                onVerticalDragEnd: (d) => swipe(d, true),
                onHorizontalDragStart: (_) => dragDistance = 0,
                onHorizontalDragUpdate: (d) =>
                    dragDistance += d.primaryDelta ?? 0,
                onHorizontalDragEnd: (d) => swipe(d, false),
                onTap: () => start(ms, playing),
              ),
            ),
          if (portrait && (!controls || streamError != null || urls == null))
            Positioned(
              top: 0,
              left: 0,
              child: BackButton(color: Colors.white, onPressed: back),
            ),
          if (portrait && error != null)
            Center(
              child: TextButton(onPressed: details, child: Text('$error · 重试')),
            ),
          if (busy ||
              buffering && streamError == null ||
              portrait && info == null && error == null)
            const Center(child: CircularProgressIndicator()),
          if (full && !controls || full && streamError != null)
            Align(
              alignment: Alignment.topLeft,
              child: BackButton(color: Colors.white, onPressed: toggleFull),
            ),
        ],
      ),
    );
    if (!portrait) return stage;
    final prevVideo = author != null
        ? (author!.index > 0 ? author!.videos[author!.index - 1] : null)
        : (flow != null && flow!.index > 0
              ? flow!.videos[flow!.index - 1]
              : null);
    final nextVideo = author != null
        ? (author!.index + 1 < author!.videos.length
              ? author!.videos[author!.index + 1]
              : null)
        : (flow != null && flow!.index + 1 < flow!.videos.length
              ? flow!.videos[flow!.index + 1]
              : nextPreviewVideo);
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final h = constraints.maxHeight > 0 ? constraints.maxHeight : 720.0;
          return ValueListenableBuilder<Offset>(
            valueListenable: swipeOffset,
            child: stage,
            builder: (_, offset, child) => Stack(
              fit: StackFit.expand,
              children: [
                Transform.translate(offset: offset, child: child),
                if (offset.dy < -1 && nextVideo != null)
                  Transform.translate(
                    offset: Offset(0, h + offset.dy),
                    child: _previewPage(nextVideo),
                  ),
                if (offset.dy > 1 && prevVideo != null)
                  Transform.translate(
                    offset: Offset(0, -h + offset.dy),
                    child: _previewPage(prevVideo),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _previewPage(Video v) => ColoredBox(
    color: Colors.black,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Artwork(
              v.cover,
              width: double.infinity,
              height: double.infinity,
              radius: 0,
            ),
          ),
        ),
        Positioned(
          left: 18,
          right: 76,
          bottom: 90,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (v.owner.isNotEmpty)
                Text(
                  v.owner,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                v.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 19,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  String? relatedId, relatedError;
  List<VideoCard>? recommendations;
  bool openingRelated = false, suspended = false;
  Future<void> loadRelated({bool retry = false}) async {
    final id = selected?.bvid;
    if (id == null || (!retry && id == relatedId)) {
      return;
    }
    setState(() {
      relatedId = id;
      recommendations = null;
      relatedError = null;
    });
    try {
      final items = await widget.api.related(id);
      if (mounted && relatedId == id) {
        setState(() => recommendations = items);
      }
    } catch (e) {
      if (mounted && relatedId == id) {
        setState(() => relatedError = videoError(e));
      }
    }
  }

  Watch childWatch(Video target, List<Video>? feed) => Watch(
    api: widget.api,
    player: widget.player,
    video: target,
    add: widget.add,
    remove: widget.remove,
    saved: widget.saved,
    onFavorites: widget.onFavorites,
    feed: feed,
  );

  Future<void> openRelated(Video target) => openDetailRoute(
    childWatch(target, recommendations?.map((row) => row.video).toList()),
  );

  Future<void> openDetailRoute(Widget page) async {
    if (openingRelated || busy || saving || leaving) {
      return;
    }
    openingRelated = true;
    try {
      if (channel != null) {
        await command('pause');
      }
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      // Release the decoder while a related detail page is on top. The
      // replacement view reloads at the paused position when we return.
      if (channel != null && streamError == null) {
        generation++;
        timer?.cancel();
        channel = null;
        disposeTextureSession();
        playing = false;
        buffering = false;
        setState(() => suspended = true);
      }
      final transfer = await Navigator.push<Transfer>(
        context,
        MaterialPageRoute(builder: (_) => page),
      );
      if (!mounted) {
        return;
      }
      if (transfer != null) {
        Navigator.pop(context, transfer);
      } else {
        setState(() => suspended = false);
        if (urls != null && channel == null && !textureUnsupported) {
          unawaited(ensureTextureSession());
        }
      }
    } finally {
      openingRelated = false;
    }
  }

  Widget detailAction(String label, IconData icon, VoidCallback? action) =>
      IconButton.filledTonal(
        tooltip: label,
        onPressed: action,
        style: IconButton.styleFrom(fixedSize: const Size.square(44)),
        icon: Icon(icon),
      );

  Widget body(WatchInfo detail, Video v) {
    final saved = widget.saved(v);
    return ListView(
      key: PageStorageKey('description-${v.bvid}'),
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          v.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                [
                  viewsLabel(detail.views),
                  '${detail.bullets} 条弹幕',
                  detail.date,
                ].where((s) => s.isNotEmpty).join('   ·   '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (detail.description.isNotEmpty)
              IconButton(
                tooltip: expanded ? '收起简介' : '展开简介',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                onPressed: () => setState(() => expanded = !expanded),
                icon: Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: const Key('creator-link'),
                borderRadius: BorderRadius.circular(24),
                onTap: () {
                  if (detail.author <= 0) {
                    notice(context, '暂无作者主页');
                    return;
                  }
                  openDetailRoute(
                    _CreatorPage(
                      api: widget.api,
                      info: detail,
                      current: v,
                      showLocate:
                          playing &&
                          urls != null &&
                          info?.author == detail.author,
                      buildWatch: (target, feed) => childWatch(target, feed),
                    ),
                  );
                },
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      avatar(detail.face),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          v.owner.isEmpty ? 'UP 主' : v.owner,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ),
            ),
            detailAction(
              saved ? '移出播放列表' : '加入播放列表',
              saved ? Icons.playlist_add_check : Icons.playlist_add,
              saving
                  ? null
                  : saved
                  ? (widget.remove != null
                        ? removeSaved
                        : () => notice(context, '已在播放列表中'))
                  : save,
            ),
            const SizedBox(width: 10),
            detailAction('只听音频', Icons.headphones, busy ? null : listen),
            const SizedBox(width: 10),
            detailAction(
              '竖屏播放',
              Icons.stay_current_portrait,
              busy || info == null ? null : togglePortrait,
            ),
          ],
        ),
        if (detail.parts.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, part) in detail.parts.indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: part == v,
                      onSelected: (_) => choose(part),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 200),
                        child: Text(
                          'P${i + 1} ${part.part}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (expanded && detail.description.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text('简介', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SelectableText(detail.description),
        ],
        if (discussion!.main.rows.isNotEmpty && !discussion!.latest) ...[
          const SizedBox(height: 18),
          Card(
            child: ListTile(
              title: const Text('热门评论'),
              subtitle: Builder(
                builder: (context) {
                  final reply = discussion!.main.rows.first;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (reply.message.trim().isNotEmpty)
                        Text(
                          reply.message,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (reply.pictures.isNotEmpty)
                        CommentPictures(reply.pictures, compact: true),
                    ],
                  );
                },
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: showChat,
            ),
          ),
        ],
        const SizedBox(height: 22),
        const Text(
          '相关推荐',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),
        if (relatedError != null)
          TextButton.icon(
            onPressed: () => loadRelated(retry: true),
            icon: const Icon(Icons.refresh),
            label: Text('$relatedError · 重试'),
          )
        else if (recommendations == null)
          const LinearProgressIndicator()
        else if (recommendations!.isEmpty)
          const Text('暂无相关推荐')
        else
          for (final card in recommendations!)
            VideoResultRow(
              key: ValueKey(card.video.bvid),
              card: card,
              onTap: () => openRelated(card.video),
            ),
      ],
    );
  }

  Widget lower() {
    if (settingsOpen) {
      return DanmakuSettings(dm, closePanel);
    }
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: Row(
            children: [
              TabBar(
                controller: detailTabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                dividerColor: Colors.transparent,
                labelColor: colors.primary,
                unselectedLabelColor: colors.onSurfaceVariant,
                tabs: [
                  const Tab(text: '简介'),
                  Tab(text: '评论 ${info!.comments}'),
                ],
              ),
              if (urls != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton.tonal(
                      onPressed: send,
                      child: const Text(
                        '发条弹幕…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: TabBarView(
            controller: detailTabs,
            children: [body(info!, selected!), Comments(discussion!, jump)],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !immersive && !showComments && !settingsOpen,
    onPopInvokedWithResult: (pop, _) {
      if (!pop && (immersive || settingsOpen || showComments)) {
        back();
      }
    },
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: immersive ? Colors.black : null,
      appBar: immersive
          ? null
          : AppBar(
              leading: BackButton(onPressed: back),
              title: const Text('视频详情'),
              actions: [
                IconButton(
                  tooltip: '下载到本地',
                  onPressed: busy || selected == null
                      ? null
                      : () => showDownloadSheet(
                          context,
                          api: widget.api,
                          video: selected!,
                        ),
                  icon: const Icon(Icons.download_rounded),
                ),
              ],
              centerTitle: true,
            ),
      body: SafeArea(
        top: portrait,
        bottom: !full,
        left: !full,
        right: !full,
        child: LayoutBuilder(
          builder: (_, box) => Column(
            children: [
              SizedBox(
                height: immersive
                    ? box.maxHeight
                    : math.min(box.maxHeight * .62, box.maxWidth * 9 / 16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    surface(),
                    if (immersive && (side || settingsOpen)) ...[
                      GestureDetector(
                        onTap: closePanel,
                        behavior: HitTestBehavior.opaque,
                      ),
                      Positioned(
                        right: 0,
                        top: portrait ? box.maxHeight * .32 : 0,
                        bottom: 0,
                        width: portrait
                            ? box.maxWidth
                            : math.min(360, box.maxWidth * .88),
                        child: settingsOpen
                            ? DanmakuSettings(dm, closePanel)
                            : Comments(discussion!, jump, close: closePanel),
                      ),
                    ],
                  ],
                ),
              ),
              if (!immersive)
                Expanded(
                  child: info != null
                      ? lower()
                      : Center(
                          child: error == null
                              ? const CircularProgressIndicator()
                              : TextButton(
                                  onPressed: details,
                                  child: Text('$error · 点击重试'),
                                ),
                        ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
