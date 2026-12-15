part of 'watch.dart';

extension _PortraitActions on _WatchState {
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
        );
      }
      updateFavorite();
      if (urls == null) {
        start(0, true);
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
    if (dragDistance.abs() < 45 && velocity.abs() < 350) {
      return;
    }
    final positive = velocity.abs() >= 350 ? velocity > 0 : dragDistance > 0;
    if (vertical) {
      move(positive ? 1 : -1);
    } else if (!positive && author == null) {
      enterAuthor();
    } else if (positive && author != null) {
      exitAuthor();
    }
  }

  void enterAuthor() {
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
      final video = await (a?.target(delta) ?? flow!.target(delta));
      if (!mounted || navigationId != token) {
        return;
      }
      final detail = await widget.api.detail(video);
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
      final returning = a != null && a.entry.bvid == part.bvid;
      await switchTo(
        detail,
        returning ? a.entry : part,
        returning ? a.ms : 0,
        returning ? a.playing : true,
      );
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

  Future<void> switchTo(WatchInfo detail, Video part, int at, bool play) async {
    final token = ++generation;
    timer?.cancel();
    boost(false);
    if (channel != null) {
      await command('pause');
    }
    if (!mounted || token != generation || leaving) {
      return;
    }
    busy = false;
    buffering = false;
    dragging = null;
    discussion?.dispose();
    info = detail;
    selected = part;
    discussion = Discussion(widget.api, detail)..addListener(redraw);
    if (detail.aid > 0) {
      discussion!.load();
    }
    expanded = false;
    settingsOpen = side = false;
    detailTabs.index = 0;
    updateFavorite();
    await start(at, play);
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
    final chosen = await showModalBottomSheet<Video>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _WorksSheet(a, selected!.bvid),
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
  const _WorksSheet(this.a, this.current);
  final AuthorFeed a;
  final String current;
  @override
  State<_WorksSheet> createState() => _WorksState();
}

class _WorksState extends State<_WorksSheet> {
  int page = 0;
  bool more = true, loading = false;
  String? error;
  final items = <Video>[];
  @override
  void initState() {
    super.initState();
    fetch();
  }

  Future<void> fetch() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.a.api.works(widget.a.info.author, page + 1);
      page++;
      items.addAll(data.videos);
      more = page * 30 < data.total && data.videos.isNotEmpty;
    } catch (e) {
      error = videoError(e);
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .7,
      child: Column(
        children: [
          ListTile(
            title: Text('${widget.a.entry.owner} · 作品集'),
            trailing: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: items.length + 1,
              itemBuilder: (_, i) {
                if (i == items.length) {
                  return Center(
                    child: loading
                        ? const CircularProgressIndicator()
                        : more
                        ? TextButton(
                            onPressed: fetch,
                            child: Text(error == null ? '加载更多' : '$error · 重试'),
                          )
                        : const Text('已加载全部作品'),
                  );
                }
                final v = items[i];
                return ListTile(
                  leading: Artwork(v.cover, width: 82, height: 48),
                  title: Text(
                    v.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: v.bvid == widget.current,
                  onTap: () => Navigator.pop(context, v),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
