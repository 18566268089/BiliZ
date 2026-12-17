part of 'watch.dart';

class _CreatorPage extends StatefulWidget {
  const _CreatorPage({
    required this.api,
    required this.info,
    required this.current,
    required this.buildWatch,
    this.showLocate = false,
  });
  final BiliApi api;
  final WatchInfo info;
  final Video current;
  final Watch Function(Video, List<Video>) buildWatch;
  final bool showLocate;

  @override
  State<_CreatorPage> createState() => _CreatorPageState();
}

class _CreatorPageState extends State<_CreatorPage> {
  Creator? profile;
  final works = <Video>[];
  final viewCounts = <String, int>{};
  final publishDates = <String, int>{};
  final scroll = ScrollController();
  final pages = <(bool, int), Works>{};
  int first = 1, page = 0, total = 0, revision = 0;
  bool popular = false,
      locating = false,
      loading = false,
      more = true,
      profileFailed = false;
  String? error;
  static const footerHeight = 144.0;
  double get rowHeight =>
      math.max(80.0, MediaQuery.textScalerOf(context).scale(14) * 4 + 20);

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    loadProfile();
    loadWorks();
  }

  Future<void> loadProfile() async {
    try {
      final data = await widget.api.creator(widget.info.author);
      if (mounted) setState(() => profile = data);
    } catch (_) {
      if (mounted) setState(() => profileFailed = true);
    }
  }

  void sort(bool hot) {
    if (popular == hot) return;
    revision++;
    popular = hot;
    first = 1;
    page = total = 0;
    more = true;
    loading = locating = false;
    works.clear();
    scroll.jumpTo(0);
    loadWorks();
  }

  Future<Works> fetch(int n) async {
    final key = (popular, n);
    return pages[key] ??= await widget.api.works(
      widget.info.author,
      n,
      popular: popular,
    );
  }

  void display(int from, int to) {
    first = from;
    page = to;
    final last = pages[(popular, to)]!;
    total = last.total;
    more = page * 30 < total && last.videos.isNotEmpty;
    final seen = <String>{};
    works.clear();
    for (int n = from; n <= to; n++) {
      final batch = pages[(popular, n)]!;
      for (int i = 0; i < batch.videos.length; i++) {
        final v = batch.videos[i];
        if (i < batch.views.length) viewCounts[v.bvid] = batch.views[i];
        if (i < batch.dates.length) publishDates[v.bvid] = batch.dates[i];
        if (seen.add(v.bvid)) works.add(v);
      }
    }
  }

  String _formatDate(int seconds) {
    if (seconds <= 0) return '';
    return DateTime.fromMillisecondsSinceEpoch(
      seconds * 1000,
    ).toString().split(' ').first;
  }

  Future<void> loadWorks({bool earlier = false}) async {
    if (loading || locating || (earlier ? first == 1 : !more)) return;
    final token = revision;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await fetch(earlier ? first - 1 : page + 1);
      if (!mounted || token != revision) return;
      display(earlier ? first - 1 : first, earlier ? page : page + 1);
    } catch (e) {
      if (mounted && token == revision) {
        if (earlier) {
          notice(context, videoError(e));
        } else {
          error = videoError(e);
        }
      }
    } finally {
      if (mounted && token == revision) setState(() => loading = false);
    }
  }

  // Search server-sorted pages by date or view count, verifying every hit by BV id.
  Future<int?> findPage(int token) async {
    int low = 1, high = (total + 29) ~/ 30;
    final target = popular ? widget.info.views : widget.info.published;
    Future<bool> matches(int n) async {
      final batch = await fetch(n);
      return batch.videos.any((v) => v.bvid == widget.current.bvid);
    }

    while (low <= high && mounted && revision == token) {
      final mid = (low + high) ~/ 2;
      if (await matches(mid)) return mid;
      if (!mounted || revision != token) return null;
      final data = pages[(popular, mid)]!;
      final ranks = popular ? data.views : data.dates;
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
    // Counts can drift between the detail request and the ranking request.
    for (final n in [low, low - 1, low + 1]) {
      if (!mounted || revision != token) return null;
      if (n >= 1 && n <= (total + 29) ~/ 30 && await matches(n)) return n;
    }
    return null;
  }

  Future<void> locate() async {
    if (loading || locating) return;
    final token = revision;
    setState(() => locating = true);
    try {
      if (!works.any((v) => v.bvid == widget.current.bvid)) {
        final n = await findPage(token);
        if (!mounted || revision != token) return;
        if (n == null) {
          notice(context, '未在当前排序中找到该视频');
          return;
        }
        setState(() {
          error = null;
          display(n, n);
        });
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || revision != token || !scroll.hasClients) return;
      final index = works.indexWhere((v) => v.bvid == widget.current.bvid);
      final position = scroll.position;
      final offset =
          position.maxScrollExtent -
          footerHeight -
          (works.length - index - .5) * rowHeight +
          position.viewportDimension / 2;
      await scroll.animateTo(
        offset.clamp(0.0, position.maxScrollExtent).toDouble(),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } catch (e) {
      if (mounted && revision == token) notice(context, videoError(e));
    } finally {
      if (mounted && revision == token) setState(() => locating = false);
    }
  }

  Future<void> open(Video video) async {
    if (video.bvid == widget.current.bvid) {
      Navigator.pop(context);
      return;
    }
    final result = await Navigator.push<Transfer>(
      context,
      MaterialPageRoute(
        builder: (_) => widget.buildWatch(video, List.of(works)),
      ),
    );
    if (mounted && result != null) Navigator.pop(context, result);
  }

  Widget header(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = profile;
    final face =
        (data != null && data.face.isNotEmpty ? data.face : widget.info.face)
            .replaceFirst('http://', 'https://');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              colors: [colors.primaryContainer, colors.surfaceContainerLow],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    foregroundImage: face.startsWith('https://')
                        ? NetworkImage(face)
                        : null,
                    onForegroundImageError: face.startsWith('https://')
                        ? (_, _) {}
                        : null,
                    child: const Icon(Icons.person_outline, size: 32),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.current.owner.isEmpty
                              ? 'UP 主'
                              : widget.current.owner,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          data == null
                              ? 'UID ${widget.info.author}'
                              : '${data.fans} 粉丝',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (data != null && data.bio.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(data.bio),
              ],
              if (profileFailed)
                TextButton(
                  onPressed: () {
                    setState(() => profileFailed = false);
                    loadProfile();
                  },
                  child: const Text('重新加载作者资料'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Text(
              page == 0 ? '作品集' : '作品集 · $total',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final hot in [false, true])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(hot ? '热门视频' : '最新发布'),
                  showCheckmark: false,
                  selected: popular == hot,
                  onSelected: (_) => sort(hot),
                ),
              ),
          ],
        ),
        if (first > 1)
          Center(
            child: TextButton(
              onPressed: loading || locating
                  ? null
                  : () => loadWorks(earlier: true),
              child: const Text('加载上一页'),
            ),
          ),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('作者主页'), centerTitle: true),
    floatingActionButton: widget.showLocate
        ? FloatingActionButton.small(
            heroTag: null,
            tooltip: '定位当前视频',
            onPressed: loading || locating || page == 0 ? null : locate,
            child: locating
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
          )
        : null,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            SliverToBoxAdapter(child: header(context)),
            SliverFixedExtentList.builder(
              itemExtent: rowHeight,
              itemCount: works.length,
              itemBuilder: (context, index) {
                final v = works[index];
                final current = v.bvid == widget.current.bvid;
                final colors = Theme.of(context).colorScheme;
                final views = viewCounts[v.bvid] ?? 0;
                final date = _formatDate(publishDates[v.bvid] ?? 0);
                return Material(
                  borderRadius: BorderRadius.circular(12),
                  color: current ? colors.primaryContainer : Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => open(v),
                    child: Row(
                      children: [
                        const SizedBox(width: 6),
                        Stack(
                          children: [
                            Artwork(v.cover, width: 112, height: 64),
                            if (v.durationSeconds > 0)
                              Positioned(
                                right: 4,
                                bottom: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    formatTime(v.durationSeconds),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  if (current) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.primary,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '当前视频',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (views > 0) ...[
                                    Icon(
                                      Icons.play_circle_outline_rounded,
                                      size: 13,
                                      color: colors.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      current
                                          ? compactViews(views)
                                          : '${compactViews(views)}播放',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                  const Spacer(),
                                  if (date.isNotEmpty)
                                    Text(
                                      date,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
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
                    padding: const EdgeInsets.only(top: 16),
                    child: loading
                        ? const CircularProgressIndicator()
                        : more
                        ? TextButton(
                            onPressed: loadWorks,
                            child: Text(error == null ? '加载更多' : '$error · 重试'),
                          )
                        : Text(works.isEmpty ? '暂无公开作品' : '已加载全部作品'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
