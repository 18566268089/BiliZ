import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bili_api.dart';
import 'downloads_page.dart';
import 'local_history.dart';
import 'models.dart';
import 'portrait_profile.dart';
import 'ui_components.dart';

String viewsLabel(int n) =>
    '${n >= 10000 ? '${(n / 10000).toStringAsFixed(1)} 万' : n} 播放';
String compactViews(int n) =>
    n >= 10000 ? '${(n / 10000).toStringAsFixed(1)}万' : '$n';
String videoError(Object e) => e is BiliException ? e.message : '加载失败，请检查网络后重试';

class Discover extends StatefulWidget {
  const Discover({
    super.key,
    required this.api,
    required this.open,
    this.onSearchResult,
    this.onAddPlaylist,
    required this.settings,
    required this.openFeed,
    this.openTabFeed,
    required this.mini,
    this.refreshToken = 0,
  });
  final BiliApi api;
  final ValueChanged<Video> open;
  final void Function(Video, String)? onSearchResult;
  final Future<void> Function(Video)? onAddPlaylist;
  final VoidCallback settings;
  final void Function(Video, List<Video>, int, bool) openFeed;
  final void Function(Video, List<Video>, int, bool, String)? openTabFeed;
  final Widget mini;
  final int refreshToken;
  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> with TickerProviderStateMixin {
  static const _tabsKey = 'home.tabs.v1';
  static const _presets = ['音乐', '翻唱', '吉他', '科普', '动漫', '游戏', '美食', '白噪音'];
  final prefs = SharedPreferencesAsync();
  final List<String> customTabs = [];
  late TabController tabs;
  final Map<int, int> tabRefreshTokens = {};
  final Map<String, ({List<Video> videos, int page})> tabSnapshots = {};
  final Set<String> _portraitOpened = {};
  bool _openingPortrait = false;

  List<String> get allTabs => ['推荐', ...customTabs];

  Future<void> _openActivePortrait() async {
    if (_openingPortrait) return;
    final idx = tabs.index;
    final names = allTabs;
    if (idx < 0 || idx >= names.length) return;
    final name = names[idx];
    final initialSnap = tabSnapshots[name];
    if (initialSnap == null || initialSnap.videos.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('当前频道正在加载，请稍候')));
      return;
    }

    _openingPortrait = true;
    try {
      var current = initialSnap;
      await localHistory.ensureLoaded();
      final seen = <String>{
        ..._portraitOpened,
        ...portraitProfile.recent,
        ...localHistory.items.map((e) => e.video.bvid),
      };

      Video? pickFrom(List<Video> list) {
        for (final v in list) {
          if (v.bvid.isNotEmpty && !seen.contains(v.bvid)) return v;
        }
        return null;
      }

      var chosen = pickFrom(current.videos);
      if (chosen == null) {
        // Current batch exhausted: fetch a fresh page for this tab.
        try {
          if (idx == 0) {
            final next = await widget.api.recommendations(current.page + 1);
            if (next.items.isNotEmpty) {
              current = (
                videos: next.items.map((c) => c.video).toList(),
                page: current.page + 1,
              );
              tabSnapshots[name] = current;
              chosen = pickFrom(current.videos);
            }
          } else {
            final next = await widget.api.search(name, current.page + 1);
            if (next.items.isNotEmpty) {
              current = (
                videos: next.items.map((c) => c.video).toList(),
                page: current.page + 1,
              );
              tabSnapshots[name] = current;
              chosen = pickFrom(current.videos);
            }
          }
        } catch (_) {
          /* Fall back to rotating the existing batch on network failure. */
        }
      }

      if (!mounted) return;
      final target =
          chosen ??
          current.videos.firstWhere(
            (v) => !_portraitOpened.contains(v.bvid),
            orElse: () {
              _portraitOpened.clear();
              return current.videos.first;
            },
          );
      _portraitOpened.add(target.bvid);
      final ordered = [
        target,
        ...current.videos.where((v) => v.bvid != target.bvid),
      ];
      if (idx == 0 || widget.openTabFeed == null) {
        widget.openFeed(target, ordered, current.page, true);
      } else {
        widget.openTabFeed!(target, ordered, current.page, true, name);
      }
    } finally {
      _openingPortrait = false;
    }
  }

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 1, vsync: this);
    _loadTabs();
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant Discover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      final idx = tabs.index;
      setState(() {
        tabRefreshTokens[idx] = (tabRefreshTokens[idx] ?? 0) + 1;
      });
    }
  }

  void _rebuildController({int? targetIndex}) {
    final nextIndex = (targetIndex ?? tabs.index).clamp(0, allTabs.length - 1);
    final old = tabs;
    tabs = TabController(
      length: allTabs.length,
      initialIndex: nextIndex,
      vsync: this,
    );
    old.dispose();
  }

  Future<void> _loadTabs() async {
    try {
      final saved = await prefs.getStringList(_tabsKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        final cleaned = <String>[];
        for (final t in saved) {
          final name = t.trim();
          if (name.isNotEmpty &&
              name != '推荐' &&
              !cleaned.any((e) => e.toLowerCase() == name.toLowerCase())) {
            cleaned.add(name);
          }
        }
        if (cleaned.isNotEmpty) {
          setState(() {
            customTabs
              ..clear()
              ..addAll(cleaned.take(15));
            _rebuildController(targetIndex: 0);
          });
        }
      }
    } catch (_) {
      /* Keep default tab if preferences cannot be read. */
    }
  }

  Future<void> _saveTabs() async {
    try {
      await prefs.setStringList(_tabsKey, customTabs);
    } catch (_) {
      /* Ignore storage write failures. */
    }
  }

  Future<void> _manageTabs() async {
    final input = TextEditingController();
    String? err;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> addTab(String raw) async {
            final name = raw.trim();
            if (name.isEmpty) {
              update(() => err = '请输入频道名称');
              return;
            }
            if (name == '推荐' ||
                customTabs.any((e) => e.toLowerCase() == name.toLowerCase())) {
              update(() => err = '该频道已存在');
              return;
            }
            if (name.runes.length > 12) {
              update(() => err = '频道名称不能超过 12 个字');
              return;
            }
            if (customTabs.length >= 15) {
              update(() => err = '最多添加 15 个自定义频道');
              return;
            }
            setState(() {
              customTabs.add(name);
              _rebuildController(targetIndex: allTabs.length - 1);
            });
            await _saveTabs();
            input.clear();
            update(() => err = null);
          }

          Future<void> removeTab(String name) async {
            setState(() {
              customTabs.remove(name);
              _rebuildController();
            });
            await _saveTabs();
            update(() {});
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '管理首页频道 Tab',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Text(
                  '添加后可在首页左右滑切换，每个自定义频道只刷对应主题视频。',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        textInputAction: TextInputAction.done,
                        onSubmitted: addTab,
                        onChanged: (_) {
                          if (err != null) update(() => err = null);
                        },
                        decoration: InputDecoration(
                          hintText: '输入频道名，如 音乐 / 吉他 / 科普…',
                          errorText: err,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => addTab(input.text),
                      child: const Text('添加'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  '我的频道',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const Chip(label: Text('推荐 · 固定')),
                    for (final name in customTabs)
                      InputChip(
                        label: Text(name),
                        onPressed: () {
                          final idx = allTabs.indexOf(name);
                          if (idx >= 0) tabs.animateTo(idx);
                          Navigator.pop(ctx);
                        },
                        onDeleted: () => removeTab(name),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  '推荐添加',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final preset in _presets)
                      if (!customTabs.contains(preset))
                        ActionChip(
                          label: Text('+ $preset'),
                          onPressed: () => addTab(preset),
                        ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    input.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final names = allTabs;
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 6, 2),
          child: Row(
            children: [
              const Text(
                '首页',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: SearchBar(
                  elevation: const WidgetStatePropertyAll(0),
                  constraints: const BoxConstraints(minHeight: 40),
                  leading: const Icon(Icons.search),
                  hintText: '搜索视频',
                  readOnly: true,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VideoSearch(
                        api: widget.api,
                        open: widget.open,
                        onSearchResult: widget.onSearchResult,
                        mini: widget.mini,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: widget.settings,
                icon: const Icon(Icons.settings_outlined),
                tooltip: '设置',
              ),
              IconButton(
                onPressed: _openActivePortrait,
                icon: const Icon(Icons.stay_current_portrait),
                tooltip: '竖屏',
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  dividerColor: colors.outlineVariant.withValues(alpha: .45),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.normal,
                  ),
                  tabs: [for (final name in names) Tab(text: name)],
                ),
              ),
              IconButton(
                tooltip: '添加或管理频道',
                onPressed: _manageTabs,
                icon: Icon(Icons.add_rounded, color: colors.primary),
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [
              for (int i = 0; i < names.length; i++)
                _DiscoverTabPage(
                  key: ValueKey('tab-${names[i]}'),
                  api: widget.api,
                  topic: i == 0 ? null : names[i],
                  refreshToken: tabRefreshTokens[i] ?? 0,
                  onAddPlaylist: widget.onAddPlaylist,
                  onSnapshot: (list, page) {
                    tabSnapshots[names[i]] = (videos: list, page: page);
                  },
                  openFeed: (video, list, page, portrait) {
                    if (i == 0 || widget.openTabFeed == null) {
                      widget.openFeed(video, list, page, portrait);
                    } else {
                      widget.openTabFeed!(video, list, page, portrait, names[i]);
                    }
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DiscoverTabPage extends StatefulWidget {
  const _DiscoverTabPage({
    super.key,
    required this.api,
    required this.topic,
    required this.refreshToken,
    required this.openFeed,
    this.onSnapshot,
    this.onAddPlaylist,
  });

  final BiliApi api;
  final String? topic;
  final int refreshToken;
  final void Function(Video, List<Video>, int, bool) openFeed;
  final void Function(List<Video>, int)? onSnapshot;
  final Future<void> Function(Video)? onAddPlaylist;

  @override
  State<_DiscoverTabPage> createState() => _DiscoverTabPageState();
}

class _DiscoverTabPageState extends State<_DiscoverTabPage>
    with AutomaticKeepAliveClientMixin {
  final scroll = ScrollController();
  List<VideoCard> items = [];
  bool popular = false;
  bool loading = false;
  int page = 0;
  String? error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _DiscoverTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      if (scroll.hasClients && scroll.offset > 0) {
        scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
      refresh();
    }
  }

  Future<void> refresh() async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (widget.topic == null) {
        final next = await widget.api.recommendations(page + 1);
        if (next.items.isEmpty) {
          throw const BiliException('暂无推荐视频');
        }
        items = next.items;
        popular = next.popular;
        page++;
        widget.onSnapshot?.call(items.map((c) => c.video).toList(), page);
      } else {
        final nextPage = page + 1;
        final res = await widget.api.search(widget.topic!, nextPage);
        if (res.items.isEmpty) {
          if (page > 0) {
            // Loop back to page 1 when a topic reaches the end.
            page = 0;
            final first = await widget.api.search(widget.topic!, 1);
            items = first.items;
            page = 1;
          } else {
            throw BiliException('暂未找到「${widget.topic}」相关视频');
          }
        } else {
          items = res.items;
          page = nextPage;
        }
        popular = false;
        widget.onSnapshot?.call(items.map((c) => c.video).toList(), page);
      }
    } catch (e) {
      error = videoError(e);
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  Future<void> _showCardMenu(VideoCard card) async {
    final action = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                card.video.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.download_rounded),
              title: const Text('下载到本地'),
              subtitle: const Text('支持完整视频或仅下载音频'),
              onTap: () => Navigator.pop(ctx, 1),
            ),
            if (widget.onAddPlaylist != null)
              ListTile(
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('加入播放列表'),
                onTap: () => Navigator.pop(ctx, 2),
              ),
            ListTile(
              leading: const Icon(Icons.stay_current_portrait),
              title: const Text('竖屏播放'),
              onTap: () => Navigator.pop(ctx, 3),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 1) {
      await showDownloadSheet(context, api: widget.api, video: card.video);
    } else if (action == 2 && widget.onAddPlaylist != null) {
      await widget.onAddPlaylist!(card.video);
    } else if (action == 3) {
      widget.openFeed(
        card.video,
        items.map((c) => c.video).toList(),
        page,
        true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: refresh,
      child: CustomScrollView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (loading)
            const SliverToBoxAdapter(child: LinearProgressIndicator()),
          if (error != null)
            SliverToBoxAdapter(
              child: Center(
                child: TextButton(
                  onPressed: refresh,
                  child: Text('$error · 点击重试'),
                ),
              ),
            ),
          if (items.isNotEmpty)
            SliverLayoutBuilder(
              builder: (context, constraints) {
                const pad = 6.0;
                const gap = 6.0;
                final cardWidth =
                    ((constraints.crossAxisExtent - pad * 2 - gap) / 2)
                        .clamp(120.0, 420.0);
                final thumbHeight = cardWidth * 3 / 4;
                final scale = MediaQuery.textScalerOf(
                  context,
                ).scale(13) / 13.0;
                final infoHeight = 64.0 * scale.clamp(1.0, 1.4);
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(pad, 4, pad, 16),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: gap,
                      mainAxisExtent: thumbHeight + infoHeight,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) {
                        final card = items[i];
                        return _FeedVideoCard(
                          card: card,
                          tag: widget.topic ?? (popular ? '热门' : null),
                          onTap: () => widget.openFeed(
                            card.video,
                            items.map((c) => c.video).toList(),
                            page,
                            false,
                          ),
                          onMore: () => _showCardMenu(card),
                        );
                      },
                      childCount: items.length,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FeedVideoCard extends StatelessWidget {
  const _FeedVideoCard({
    required this.card,
    required this.onTap,
    required this.onMore,
    this.tag,
  });

  final VideoCard card;
  final String? tag;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final video = card.video;
    return Material(
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Artwork(
                    video.cover,
                    width: double.infinity,
                    height: double.infinity,
                    radius: 0,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.5, 1.0],
                        colors: [Colors.transparent, Colors.black87],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 6,
                    right: 6,
                    bottom: 5,
                    child: Row(
                      children: [
                        if (card.views > 0) ...[
                          const Icon(
                            Icons.play_circle_outline_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            compactViews(card.views),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (video.durationSeconds > 0)
                          Text(
                            formatTime(video.durationSeconds),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 5, 4, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      children: [
                        if (tag != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              tag!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: colors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            video.owner,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: onMore,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.more_vert_rounded,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.video);
  final Video video;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Artwork(video.cover, width: double.infinity, height: double.infinity),
        if (video.durationSeconds > 0)
          Positioned(
            right: 6,
            bottom: 5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                formatTime(video.durationSeconds),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
          ),
      ],
    ),
  );
}

class VideoSearch extends StatefulWidget {
  const VideoSearch({
    super.key,
    required this.api,
    required this.open,
    this.onSearchResult,
    required this.mini,
  });
  final BiliApi api;
  final ValueChanged<Video> open;
  final void Function(Video, String)? onSearchResult;
  final Widget mini;
  @override
  State<VideoSearch> createState() => _SearchState();
}

class _SearchState extends State<VideoSearch> {
  static const _historyKey = 'search.history.v1';
  static const _orders = [
    ('totalrank', '综合'),
    ('click', '最多播放'),
    ('pubdate', '最新发布'),
  ];
  final prefs = SharedPreferencesAsync();
  final query = TextEditingController();
  final items = <VideoCard>[];
  final history = <String>[];
  String keyword = '';
  String order = 'totalrank';
  int page = 0, request = 0;
  bool more = false, loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final saved = await prefs.getStringList(_historyKey);
      if (saved != null && mounted) {
        setState(() {
          history
            ..clear()
            ..addAll(saved.where((e) => e.trim().isNotEmpty).take(15));
        });
      }
    } catch (_) {
      /* Ignore storage errors. */
    }
  }

  Future<void> _saveHistory() async {
    try {
      await prefs.setStringList(_historyKey, history);
    } catch (_) {
      /* Ignore storage errors. */
    }
  }

  void _recordHistory(String term) {
    history.remove(term);
    history.insert(0, term);
    if (history.length > 15) {
      history.removeRange(15, history.length);
    }
    _saveHistory();
  }

  Future<void> search({bool next = false, String? overrideOrder}) async {
    if (!next) {
      if (query.text.trim().isEmpty) {
        return;
      }
      FocusScope.of(context).unfocus();
      keyword = query.text.trim();
      if (overrideOrder != null) order = overrideOrder;
      _recordHistory(keyword);
      page = 0;
      items.clear();
    }
    final id = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.api.search(keyword, page + 1, order: order);
      if (id != request || !mounted) {
        return;
      }
      final seen = items.map((c) => c.video.bvid).toSet();
      items.addAll(data.items.where((c) => seen.add(c.video.bvid)));
      page++;
      more = data.more;
    } catch (e) {
      if (id == request) {
        error = videoError(e);
      }
    }
    if (mounted && id == request) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 0,
      title: TextField(
        controller: query,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => search(),
        onChanged: (v) {
          if (v.trim().isEmpty && keyword.isNotEmpty) {
            setState(() {
              keyword = '';
              items.clear();
              error = null;
              more = false;
            });
          }
        },
        decoration: InputDecoration(
          hintText: '搜索视频',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(32),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [TextButton(onPressed: search, child: const Text('搜索'))],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (keyword.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  for (final option in _orders)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(option.$2),
                        showCheckmark: false,
                        selected: order == option.$1,
                        onSelected: (_) {
                          if (order != option.$1) {
                            search(overrideOrder: option.$1);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: keyword.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (history.isNotEmpty) ...[
                        Row(
                          children: [
                            const Text(
                              '搜索历史',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () {
                                setState(history.clear);
                                _saveHistory();
                              },
                              child: const Text('清空'),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final term in history)
                              InputChip(
                                label: Text(term),
                                onPressed: () {
                                  query.text = term;
                                  search();
                                },
                                onDeleted: () {
                                  setState(() => history.remove(term));
                                  _saveHistory();
                                },
                              ),
                          ],
                        ),
                      ] else
                        const Padding(
                          padding: EdgeInsets.only(top: 32),
                          child: Center(child: Text('输入关键词搜索视频')),
                        ),
                    ],
                  )
                : ListView.builder(
                    key: ValueKey((keyword, order)),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: items.length + 1,
                    itemBuilder: (_, i) {
                      if (i == items.length) {
                        return Center(
                          child: loading
                              ? const CircularProgressIndicator()
                              : error != null || more
                              ? TextButton(
                                  onPressed: () => search(next: true),
                                  child: Text(
                                    error == null ? '加载更多' : '$error · 重试',
                                  ),
                                )
                              : Text(items.isEmpty ? '未找到相关视频' : '已加载全部结果'),
                        );
                      }
                      final card = items[i];
                      return VideoResultRow(
                        card: card,
                        onTap: () => widget.onSearchResult == null
                            ? widget.open(card.video)
                            : widget.onSearchResult!(card.video, keyword),
                      );
                    },
                  ),
          ),
          widget.mini,
        ],
      ),
    ),
  );
}

class VideoResultRow extends StatelessWidget {
  const VideoResultRow({super.key, required this.card, required this.onTap});
  final VideoCard card;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          children: [
            SizedBox(
              width: MediaQuery.sizeOf(context).width.clamp(0, 480) * .34,
              child: _Thumb(card.video),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    card.video.owner,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    viewsLabel(card.views),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
