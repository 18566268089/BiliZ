import 'package:material_ui/material_ui.dart';
import 'models.dart';
import 'bili_api.dart';
import 'ui_components.dart';

String viewsLabel(int n) =>
    '${n >= 10000 ? '${(n / 10000).toStringAsFixed(1)} 万' : n} 播放';
String videoError(Object e) => e is BiliException ? e.message : '加载失败，请检查网络后重试';

class Discover extends StatefulWidget {
  const Discover({
    super.key,
    required this.api,
    required this.open,
    required this.settings,
    required this.openFeed,
    required this.mini,
  });
  final BiliApi api;
  final ValueChanged<Video> open;
  final VoidCallback settings;
  final void Function(Video, List<Video>, int, bool) openFeed;
  final Widget mini;
  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  Feed? feed;
  bool loading = false;
  int page = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (loading) {
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final next = await widget.api.recommendations(page + 1);
      if (next.items.isEmpty) {
        throw const BiliException('暂无推荐视频');
      }
      feed = next;
      page++;
    } catch (e) {
      error = videoError(e);
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = feed?.items ?? <VideoCard>[];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 6, 4),
          child: Row(
            children: [
              const Text(
                '首页',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SearchBar(
                  elevation: const WidgetStatePropertyAll(0),
                  constraints: const BoxConstraints(minHeight: 42),
                  leading: const Icon(Icons.search),
                  hintText: '搜索视频',
                  readOnly: true,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VideoSearch(
                        api: widget.api,
                        open: widget.open,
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
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
              children: [
                Row(
                  children: [
                    Text(
                      feed?.popular == true ? '热门推荐' : '为你推荐',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: items.isEmpty
                          ? null
                          : () => widget.openFeed(
                              items.first.video,
                              items.map((c) => c.video).toList(),
                              page,
                              true,
                            ),
                      icon: const Icon(Icons.stay_current_portrait, size: 18),
                      label: const Text('竖屏'),
                    ),
                    TextButton.icon(
                      onPressed: loading ? null : refresh,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('换一批'),
                    ),
                  ],
                ),
                if (loading) const LinearProgressIndicator(),
                if (error != null)
                  TextButton(onPressed: refresh, child: Text('$error · 点击重试')),
                if (items.isNotEmpty) ...[
                  GestureDetector(
                    onTap: () => widget.openFeed(
                      items.first.video,
                      items.map((c) => c.video).toList(),
                      page,
                      false,
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Artwork(
                            items.first.video.cover,
                            width: double.infinity,
                            height: double.infinity,
                            radius: 18,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black87],
                              ),
                            ),
                            padding: const EdgeInsets.all(16),
                            alignment: Alignment.bottomLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        items.first.video.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        '${items.first.video.owner}  ·  ${viewsLabel(items.first.views)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: Colors.white,
                                  size: 42,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (_, box) => Wrap(
                      spacing: 12,
                      runSpacing: 18,
                      children: [
                        for (final card in items.skip(1))
                          SizedBox(
                            width: (box.maxWidth - 12) / 2,
                            child: InkWell(
                              onTap: () => widget.openFeed(
                                card.video,
                                items.map((c) => c.video).toList(),
                                page,
                                false,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Thumb(card.video),
                                  const SizedBox(height: 7),
                                  Text(
                                    card.video.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    card.video.owner,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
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
    required this.mini,
  });
  final BiliApi api;
  final ValueChanged<Video> open;
  final Widget mini;
  @override
  State<VideoSearch> createState() => _SearchState();
}

class _SearchState extends State<VideoSearch> {
  final query = TextEditingController();
  final items = <VideoCard>[];
  String keyword = '';
  int page = 0, request = 0;
  bool more = false, loading = false;
  String? error;
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> search({bool next = false}) async {
    if (!next) {
      if (query.text.trim().isEmpty) {
        return;
      }
      FocusScope.of(context).unfocus();
      keyword = query.text.trim();
      page = 0;
      items.clear();
    }
    final id = ++request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.api.search(keyword, page + 1);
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
            const ListTile(
              title: Text(
                '视频结果',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: Text('综合排序'),
            ),
          Expanded(
            child: ListView.builder(
              key: ValueKey(keyword),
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
                            child: Text(error == null ? '加载更多' : '$error · 重试'),
                          )
                        : Text(
                            keyword.isEmpty
                                ? '输入关键词搜索视频'
                                : items.isEmpty
                                ? '未找到相关视频'
                                : '已加载全部结果',
                          ),
                  );
                }
                final card = items[i];
                return VideoResultRow(
                  card: card,
                  onTap: () => widget.open(card.video),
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
