part of 'watch.dart';

extension _PortraitActions on _WatchState {
  void resetObservation() {
    watchRecorded = false;
    retryAddress = false;
    meter = WatchMeter();
    explicitScore = null;
    warmedScore = 0;
    loadedKey = null;
    prefetchToken++;
    nextPreviewVideo = null;
    final now = playClock.elapsedMilliseconds;
    prefetchedStreams.removeWhere((_, e) => now - e.time >= 120000);
  }

  void reward(double weight, {bool seed = true}) {
    explicitScore = math.max(explicitScore ?? 0, weight);
    unawaited(portraitProfile.recordAction(selected!, weight, addSeed: seed));
    if (portrait && !leaving && author == null) unawaited(prefetchNext());
  }

  void recordCurrentWatch({bool skipped = false}) {
    if (watchRecorded || loadedKey == null || loadedKey != selected?.key) {
      return;
    }
    watchRecorded = true;
    final totalMs = duration > 0 ? duration : selected!.durationSeconds * 1000;
    if (settings.remember && selected!.cid != null) {
      unawaited(
        videoProgress.save(
          selected!.bvid,
          cid: selected!.cid!,
          ms: ms,
          durationMs: totalMs,
        ),
      );
    }
    if (settings.syncHistory &&
        info != null &&
        selected!.cid != null &&
        ms >= 5000) {
      unawaited(
        widget.api
            .reportHistory(info!.aid, selected!.cid!, ms ~/ 1000)
            .catchError((_) {}),
      );
    }
    unawaited(
      portraitProfile.recordWatch(
        selected!,
        watchedMs: meter.elapsed,
        coveredMs: meter.coverage,
        replay: meter.replay,
        skipped: skipped && streamError == null && !buffering,
        interacted: explicitScore != null,
        durationMs: totalMs,
      ),
    );
  }

  Future<void> prefetchNext() async {
    final f = flow;
    if (!portrait || author != null || f == null || leaving || !foreground) {
      return;
    }
    final token = ++prefetchToken;
    final revision = portraitProfile.revision;
    final quality = settings.videoQuality;
    bool valid() =>
        mounted &&
        !leaving &&
        foreground &&
        token == prefetchToken &&
        revision == portraitProfile.revision &&
        f == flow &&
        portrait &&
        author == null &&
        quality == settings.videoQuality;
    try {
      final queue = await f.preview(score: explicitScore ?? warmedScore);
      if (!valid() || queue.isEmpty) return;
      nextPreviewVideo = queue.first;
      final coverUrl = queue.first.cover.replaceFirst('http://', 'https://');
      if (coverUrl.startsWith('https://') && mounted) {
        unawaited(
          precacheImage(NetworkImage(coverUrl), context).catchError((_) {}),
        );
      }
      detailQueue.removeWhere((id, _) => !queue.any((v) => v.bvid == id));
      Future<void> prepareOne(Video video, {required bool warmNative}) async {
        if (!valid()) return;
        try {
          final detail = await detailQueue.putIfAbsent(
            video.bvid,
            () => widget.api.detail(video),
          );
          if (!valid()) return;
          final part = detail.parts.firstWhere(
            (p) => p.cid == video.cid,
            orElse: () => detail.parts.first,
          );
          final cached = prefetchedStreams[part.key];
          final now = playClock.elapsedMilliseconds;
          final StreamPair pair;
          if (cached != null &&
              cached.quality == quality &&
              now - cached.time < 120000) {
            pair = cached.urls;
          } else {
            pair = await widget.api.streams(part, qn: quality);
            if (!valid()) return;
            prefetchedStreams[part.key] = (
              quality: quality,
              time: playClock.elapsedMilliseconds,
              urls: pair,
            );
            while (prefetchedStreams.length > 4) {
              prefetchedStreams.remove(prefetchedStreams.keys.first);
            }
          }
          if (warmNative && valid()) {
            await channel?.invokeMethod<void>('warm', {
              'video': pair.video.toString(),
              'audio': pair.audio.toString(),
            });
          }
        } catch (_) {
          if (valid()) detailQueue.remove(video.bvid);
        }
      }

      final targets = queue.take(2).toList();
      await Future.wait([
        for (var i = 0; i < targets.length; i++)
          prepareOne(targets[i], warmNative: i == 0),
      ]);
      for (final video in queue.skip(2)) {
        if (!valid()) return;
        detailQueue.putIfAbsent(video.bvid, () => widget.api.detail(video));
      }
    } catch (_) {
      // Speculative requests must never interrupt current playback.
    }
  }

  Future<void> dislike() async {
    final current = selected;
    if (!portrait || author != null || current == null || navigating || busy) {
      return;
    }
    final action = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text(
                '减少推荐',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.thumb_down_off_alt_rounded),
              title: const Text('不感兴趣'),
              subtitle: const Text('降低类似主题与内容权重'),
              onTap: () => Navigator.pop(ctx, 1),
            ),
            if (current.owner.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.block_rounded),
                title: Text('屏蔽 UP 主：${current.owner}'),
                subtitle: const Text('竖屏不再推荐该作者的视频（可在画像中解除）'),
                onTap: () => Navigator.pop(ctx, 2),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    watchRecorded = true;
    if (action == 2 && current.owner.isNotEmpty) {
      await portraitProfile.blockCreator(current.owner);
      if (mounted) notice(context, '已屏蔽 ${current.owner}');
    } else {
      await portraitProfile.dislikeVideo(current);
      if (mounted) notice(context, '已减少此类推荐');
    }
    nextPreviewVideo = null;
    prefetchedStreams.clear();
    if (mounted) {
      await move(1);
    }
  }

  Future<void> openProfileSheet() async {
    if (navigating || busy || saving) return;
    await showPortraitProfileSheet(context);
  }

  void openCreatorPage() {
    final detail = info;
    final current = selected;
    if (detail == null || current == null || detail.author <= 0) {
      notice(context, '暂无作者主页');
      return;
    }
    openDetailRoute(
      _CreatorPage(
        api: widget.api,
        info: detail,
        current: current,
        showLocate: playing && urls != null,
        buildWatch: (target, feed) => childWatch(target, feed),
      ),
    );
  }

  void portraitToFullscreen() {
    if (navigating || saving || busy || selected == null) return;
    portrait = false;
    stopSwipeAnim();
    swipeOffset.value = Offset.zero;
    settingsOpen = side = false;
    expanded = false;
    full = true;
    controls = true;
    system(true);
    redraw();
  }

  void resetSwipeOffset() {
    animateSwipeTo(Offset.zero);
  }

  void orientPortrait(bool enabled) {
    SystemChrome.setPreferredOrientations(
      enabled ? [DeviceOrientation.portraitUp] : [],
    );
  }

  void togglePortrait() {
    if (navigating || saving || busy || selected == null) {
      return;
    }
    portrait = !portrait;
    orientPortrait(portrait);
    if (!portrait) {
      loadRelated();
      if (discussion != null &&
          discussion!.main.rows.isEmpty &&
          !discussion!.main.loading &&
          info != null &&
          info!.aid > 0) {
        discussion!.load();
      }
    }
    settingsOpen = side = false;
    detailTabs.index = 0;
    controls = true;
    expanded = false;
    if (portrait) {
      if (author == null &&
          (flow == null || flow!.videos[flow!.index].bvid != selected!.bvid)) {
        flow = PortraitFeed(
          widget.api,
          widget.feed ?? [],
          widget.initialPage,
          selected!,
          entry: widget.entry,
          query: widget.query,
        );
      }
      updateFavorite();
      if (urls == null) {
        start(0, true);
      } else {
        unawaited(prefetchNext());
      }
    }
    redraw();
  }

  void boost(bool value) {
    if (value == fast ||
        value && (!playing || busy || navigating || channel == null)) {
      return;
    }
    fast = value;
    redraw();
    command('speed', value);
  }

  void doubleTap() {
    if (busy || navigating || leaving) {
      return;
    }
    if (urls == null) {
      start(0, true);
    } else {
      command(playing ? 'pause' : 'play');
    }
  }

  void swipe(DragEndDetails end, bool vertical) {
    final velocity = end.primaryVelocity ?? 0;
    final triggered = dragDistance.abs() >= 45 || velocity.abs() >= 350;
    if (!triggered) {
      resetSwipeOffset();
      return;
    }
    final positive = velocity.abs() >= 350 ? velocity > 0 : dragDistance > 0;
    if (vertical) {
      if (!portrait ||
          side ||
          settingsOpen ||
          navigating ||
          busy ||
          saving ||
          leaving ||
          fast ||
          dragging != null) {
        resetSwipeOffset();
        return;
      }
      final h = MediaQuery.sizeOf(context).height;
      animateSwipeTo(Offset(0, positive ? h : -h));
      move(positive ? -1 : 1);
    } else if (!positive && author == null) {
      resetSwipeOffset();
      enterAuthor(openSheet: true);
    } else if (positive && author != null) {
      resetSwipeOffset();
      exitAuthor();
    } else {
      resetSwipeOffset();
    }
  }

  void enterAuthor({bool openSheet = false}) {
    if (!portrait ||
        navigating ||
        busy ||
        author != null ||
        info == null ||
        selected == null) {
      return;
    }
    if (info!.author <= 0) {
      notice(context, '没有可用的作者信息');
      return;
    }
    final a = AuthorFeed(widget.api, selected!, info!, ms, playing);
    author = a;
    reward(3, seed: false);
    controls = true;
    locating = a.locate().then((_) => true, onError: (_) => false);
    locating!.then((ok) {
      if (mounted && author == a) {
        redraw();
        if (!ok) {
          notice(context, '作品列表加载失败，滑动可重试');
        }
      }
    });
    widget.api.creator(a.info.author).then((profile) {
      if (mounted && author == a) {
        a.profile = profile;
        redraw();
      }
    }, onError: (_) {});
    redraw();
    if (openSheet) {
      unawaited(openWorks());
    }
  }

  Future<void> exitAuthor() async {
    final a = author;
    if (a == null || saving || leaving) {
      return;
    }
    if (navigating) {
      navigationId++;
      navigating = false;
    }
    if (selected?.bvid == a.entry.bvid) {
      author = null;
      redraw();
      return;
    }
    author = null;
    await switchTo(a.info, a.entry, a.ms, a.playing);
  }

  Future<void> move(int delta) async {
    if (!portrait ||
        side ||
        settingsOpen ||
        navigating ||
        busy ||
        saving ||
        leaving ||
        fast ||
        dragging != null) {
      return;
    }
    final a = author;
    final token = ++navigationId;
    navigating = true;
    redraw();
    try {
      if (a != null && locating != null) {
        await locating;
      }
      if (!mounted || navigationId != token) {
        return;
      }
      final feedback = watchRecorded
          ? -10.0
          : explicitScore ??
                (buffering || streamError != null
                    ? 0.0
                    : watchScore(
                        meter.elapsed,
                        meter.coverage,
                        duration,
                        replay: meter.replay,
                      ));
      final video =
          await (a?.target(delta) ?? flow!.target(delta, score: feedback));
      if (!mounted || navigationId != token) {
        return;
      }
      final queued = a == null ? detailQueue.remove(video.bvid) : null;
      final WatchInfo detail;
      try {
        detail = queued == null
            ? await widget.api.detail(video)
            : await queued.catchError((_) => widget.api.detail(video));
      } catch (_) {
        if (mounted && a == null && delta > 0 && navigationId == token) {
          flow!.rejectUnavailable(video);
        }
        rethrow;
      }
      if (!mounted || navigationId != token || leaving) {
        return;
      }
      if (a != null) {
        a.index += delta;
      } else {
        flow!.index += delta;
      }
      final part = detail.parts.firstWhere(
        (v) => v.cid == video.cid,
        orElse: () => detail.parts.first,
      );
      final warm = a == null ? prefetchedStreams.remove(part.key) : null;
      final cached =
          warm != null &&
              warm.quality == settings.videoQuality &&
              playClock.elapsedMilliseconds - warm.time < 120000
          ? warm.urls
          : null;
      final returning = a != null && a.entry.bvid == part.bvid;
      await switchTo(
        detail,
        returning ? a.entry : part,
        returning ? a.ms : 0,
        returning ? a.playing : true,
        preloaded: cached,
        skipped: a == null && delta > 0,
      );
      stopSwipeAnim();
      swipeOffset.value = Offset.zero;
    } catch (e) {
      if (mounted && navigationId == token) {
        resetSwipeOffset();
        notice(context, videoError(e));
      }
    } finally {
      if (mounted && navigationId == token) {
        if (swipeOffset.value != Offset.zero && !swipeAnim.isAnimating) {
          resetSwipeOffset();
        }
        navigating = false;
        redraw();
      }
    }
  }

  Future<void> switchTo(
    WatchInfo detail,
    Video part,
    int at,
    bool play, {
    StreamPair? preloaded,
    bool skipped = false,
  }) async {
    recordCurrentWatch(skipped: skipped);
    final token = ++generation;
    timer?.cancel();
    boost(false);
    if (!mounted || token != generation || leaving) {
      return;
    }
    resetObservation();
    busy = false;
    buffering = false;
    dragging = null;
    discussion?.dispose();
    info = detail;
    selected = part;
    discussion = Discussion(widget.api, detail)..addListener(redraw);
    if (!portrait && detail.aid > 0) {
      discussion!.load();
    }
    expanded = false;
    settingsOpen = side = false;
    detailTabs.index = 0;
    updateFavorite();
    await start(at, play, preloaded: preloaded);
  }

  Future<void> updateFavorite() async {
    final aid = info!.aid;
    final id = ++favoriteId;
    membership = null;
    if (widget.api.uid == null || aid == 0) {
      return;
    }
    try {
      final data = await widget.api.membership(aid);
      if (mounted && id == favoriteId) {
        membership = data;
        redraw();
      }
    } catch (_) {
      /* Tapping the star retries with an explicit message. */
    }
  }

  Future<void> favorite() async {
    if (saving || busy || navigating || info == null) {
      return;
    }
    if (widget.api.uid == null) {
      notice(context, '请先在收藏页登录 B 站');
      return;
    }
    final aid = info!.aid;
    favoriteId++;
    saving = true;
    redraw();
    try {
      final data = await widget.api.membership(aid);
      if (!mounted || info?.aid != aid) {
        return;
      }
      membership = data;
      redraw();
      if (data.folders.isEmpty) {
        notice(context, '没有可用的 B 站收藏夹');
        return;
      }
      final picked = Set.of(data.selected);
      final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .68,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text(
                      '收藏到 B 站',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    trailing: IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final f in data.folders)
                          CheckboxListTile(
                            title: Text(f.title),
                            value: picked.contains(f.id),
                            onChanged: (v) => update(() {
                              if (v == true) {
                                picked.add(f.id);
                              } else {
                                picked.remove(f.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            picked.length == data.selected.length &&
                                picked.containsAll(data.selected)
                            ? null
                            : () => Navigator.pop(ctx, true),
                        child: Text(picked.isEmpty ? '取消收藏' : '确认收藏'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (ok != true || !mounted) {
        return;
      }
      await widget.api.setMembership(aid, data.selected, picked);
      widget.onFavorites?.call();
      if (!mounted) {
        return;
      }
      membership = (folders: data.folders, selected: picked);
      if (picked.difference(data.selected).isNotEmpty && selected != null) {
        reward(6);
      }
      notice(context, picked.isEmpty ? '已取消收藏' : '已更新 B 站收藏');
    } catch (e) {
      if (mounted) {
        notice(context, videoError(e));
      }
    } finally {
      if (mounted) {
        saving = false;
        redraw();
      }
    }
  }

  Future<void> openWorks() async {
    final a = author;
    if (a == null || navigating || busy || saving) {
      return;
    }
    final showLocate =
        playing &&
        urls != null &&
        selected != null &&
        info?.author == a.info.author;
    final chosen = await showModalBottomSheet<Video>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _WorksSheet(
        a,
        selected!.bvid,
        published: info?.published ?? 0,
        showLocate: showLocate,
      ),
    );
    if (chosen == null ||
        !mounted ||
        a != author ||
        chosen.bvid == selected?.bvid) {
      return;
    }
    final token = ++navigationId;
    navigating = true;
    redraw();
    try {
      final detail = await widget.api.detail(chosen);
      if (!mounted || navigationId != token) {
        return;
      }
      final next = AuthorFeed(widget.api, a.entry, a.info, a.ms, a.playing)
        ..profile = a.profile;
      final located = AuthorFeed(widget.api, chosen, detail, 0, true);
      await located.locate();
      if (!mounted || navigationId != token) {
        return;
      }
      next
        ..videos = located.videos
        ..index = located.index
        ..total = located.total
        ..firstPage = located.firstPage
        ..lastPage = located.lastPage
        ..detached = located.detached;
      author = next;
      locating = null;
      await switchTo(detail, detail.parts.first, 0, true);
    } catch (e) {
      if (mounted && navigationId == token) {
        notice(context, videoError(e));
      }
    } finally {
      if (mounted && navigationId == token) {
        navigating = false;
        redraw();
      }
    }
  }
}

class _WorksSheet extends StatefulWidget {
  const _WorksSheet(
    this.a,
    this.current, {
    this.published = 0,
    this.showLocate = false,
  });
  final AuthorFeed a;
  final String current;
  final int published;
  final bool showLocate;
  @override
  State<_WorksSheet> createState() => _WorksState();
}

class _WorksState extends State<_WorksSheet> {
  final scroll = ScrollController();
  final pages = <int, Works>{};
  int first = 1, page = 0, total = 0;
  bool more = true, loading = false, locating = false;
  String? error;
  final items = <Video>[];
  static const headerHeight = 48.0;
  static const footerHeight = 96.0;
  double get rowHeight =>
      math.max(72.0, MediaQuery.textScalerOf(context).scale(14) * 3 + 24);

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    loadWorks();
  }

  Future<Works> fetchPage(int n) async =>
      pages[n] ??= await widget.a.api.works(widget.a.info.author, n);

  void display(int from, int to) {
    first = from;
    page = to;
    final last = pages[to]!;
    total = last.total;
    more = page * 30 < total && last.videos.isNotEmpty;
    final seen = <String>{};
    items.clear();
    for (int n = from; n <= to; n++) {
      items.addAll(pages[n]!.videos.where((v) => seen.add(v.bvid)));
    }
  }

  Future<void> loadWorks({bool earlier = false}) async {
    if (loading || locating || (earlier ? first == 1 : !more)) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await fetchPage(earlier ? first - 1 : page + 1);
      if (!mounted) return;
      display(earlier ? first - 1 : first, earlier ? page : page + 1);
    } catch (e) {
      if (mounted) {
        if (earlier) {
          notice(context, videoError(e));
        } else {
          error = videoError(e);
        }
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<int?> findPage() async {
    int low = 1, high = (total + 29) ~/ 30;
    final target = widget.published;
    Future<bool> matches(int n) async {
      final batch = await fetchPage(n);
      return batch.videos.any((v) => v.bvid == widget.current);
    }

    while (low <= high && mounted) {
      final mid = (low + high) ~/ 2;
      if (await matches(mid)) return mid;
      if (!mounted) return null;
      final ranks = pages[mid]!.dates;
      if (ranks.isEmpty || target <= 0 || ranks.last <= 0) break;
      if (target < ranks.last) {
        low = mid + 1;
      } else if (target > ranks.first) {
        high = mid - 1;
      } else {
        low = mid;
        break;
      }
    }
    for (final n in [low, low - 1, low + 1]) {
      if (!mounted) return null;
      if (n >= 1 && n <= (total + 29) ~/ 30 && await matches(n)) return n;
    }
    return null;
  }

  Future<void> locate() async {
    if (loading || locating) return;
    setState(() => locating = true);
    try {
      if (!items.any((v) => v.bvid == widget.current)) {
        final n = await findPage();
        if (!mounted) return;
        if (n == null) {
          notice(context, '未在作品集中找到该视频');
          return;
        }
        setState(() {
          error = null;
          display(n, n);
        });
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !scroll.hasClients) return;
      final index = items.indexWhere((v) => v.bvid == widget.current);
      if (index < 0) return;
      final position = scroll.position;
      final topOffset = first > 1 ? headerHeight : 0.0;
      final offset =
          topOffset + (index + .5) * rowHeight - position.viewportDimension / 2;
      await scroll.animateTo(
        offset.clamp(0.0, position.maxScrollExtent).toDouble(),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } catch (e) {
      if (mounted) notice(context, videoError(e));
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Stack(
          children: [
            Column(
              children: [
                ListTile(
                  title: Text(
                    page == 0
                        ? '${widget.a.entry.owner} · 作品集'
                        : '${widget.a.entry.owner} · 作品集 ($total)',
                  ),
                  trailing: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    controller: scroll,
                    slivers: [
                      if (first > 1)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: headerHeight,
                            child: Center(
                              child: TextButton(
                                onPressed: loading || locating
                                    ? null
                                    : () => loadWorks(earlier: true),
                                child: const Text('加载上一页'),
                              ),
                            ),
                          ),
                        ),
                      SliverFixedExtentList.builder(
                        itemExtent: rowHeight,
                        itemCount: items.length,
                        itemBuilder: (_, i) {
                          final v = items[i];
                          final current = v.bvid == widget.current;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Material(
                              borderRadius: BorderRadius.circular(12),
                              color: current
                                  ? colors.primaryContainer
                                  : Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => Navigator.pop(context, v),
                                child: Row(
                                  children: [
                                    const SizedBox(width: 6),
                                    Artwork(v.cover, width: 88, height: 52),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            v.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (current)
                                            Text(
                                              '当前视频',
                                              style: TextStyle(
                                                color: colors.primary,
                                                fontSize: 12,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: footerHeight,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: loading
                                  ? const CircularProgressIndicator()
                                  : more
                                  ? TextButton(
                                      onPressed: loadWorks,
                                      child: Text(
                                        error == null ? '加载更多' : '$error · 重试',
                                      ),
                                    )
                                  : Text(items.isEmpty ? '暂无公开作品' : '已加载全部作品'),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.showLocate)
              Positioned(
                right: 16,
                bottom: 16,
                child: FloatingActionButton.small(
                  heroTag: null,
                  tooltip: '定位当前视频',
                  onPressed: loading || locating || page == 0 ? null : locate,
                  child: locating
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
