import 'package:material_ui/material_ui.dart';

import 'bili_api.dart';
import 'discover.dart';
import 'local_history.dart';
import 'models.dart';
import 'ui_components.dart';

enum LibraryFeedKind { watchLater, history }

class LibraryFeedPage extends StatefulWidget {
  const LibraryFeedPage({
    super.key,
    required this.api,
    required this.kind,
    required this.open,
    required this.mini,
  });

  final BiliApi api;
  final LibraryFeedKind kind;
  final ValueChanged<Video> open;
  final Widget mini;

  @override
  State<LibraryFeedPage> createState() => _LibraryFeedPageState();
}

class _LibraryFeedPageState extends State<LibraryFeedPage> {
  final items = <Video>[];
  bool loading = false;
  bool hasMore = false;
  bool localTab = true;
  bool cloudLoaded = false;
  int maxCursor = 0, viewAtCursor = 0;
  String? error;

  bool get isHistory => widget.kind == LibraryFeedKind.history;
  String get title => isHistory ? '观看历史' : '稍后再看';

  @override
  void initState() {
    super.initState();
    if (isHistory) {
      localHistory.ensureLoaded();
    } else {
      localTab = false;
      load(reset: true);
    }
  }

  Future<void> load({bool reset = false}) async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
      if (reset) {
        items.clear();
        maxCursor = 0;
        viewAtCursor = 0;
        hasMore = false;
      }
    });
    try {
      if (widget.kind == LibraryFeedKind.watchLater) {
        final list = await widget.api.watchLater();
        if (!mounted) return;
        items
          ..clear()
          ..addAll(list);
        hasMore = false;
      } else {
        final page = await widget.api.history(
          max: reset ? 0 : maxCursor,
          viewAt: reset ? 0 : viewAtCursor,
        );
        if (!mounted) return;
        cloudLoaded = true;
        final seen = items.map((v) => v.bvid).toSet();
        items.addAll(page.videos.where((v) => seen.add(v.bvid)));
        maxCursor = page.max;
        viewAtCursor = page.viewAt;
        hasMore = page.hasMore;
      }
    } catch (e) {
      if (mounted) error = videoError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _clearLocalHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空本机观看历史？'),
        content: const Text('仅清空保存在本机的观看记录，不会影响 B 站云端历史。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await localHistory.clear();
    }
  }

  String _formatWatchedAt(int epochMs) {
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(epochMs),
    );
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${pad(dt.month)}-${pad(dt.day)} ${pad(dt.hour)}:${pad(dt.minute)}';
  }

  Widget _buildLocalHistory(ColorScheme colors) => ListenableBuilder(
    listenable: localHistory,
    builder: (context, _) {
      final rows = localHistory.items;
      if (rows.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_rounded,
                size: 42,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                '暂无本机观看历史',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Text(
                '在 BiliZ 中播放过的视频会自动保存在本机',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        itemCount: rows.length,
        itemBuilder: (_, i) {
          final entry = rows[i];
          final v = entry.video;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.open(v),
              child: Row(
                children: [
                  Artwork(v.cover, width: 112, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (v.owner.isNotEmpty) v.owner,
                            if (v.durationSeconds > 0)
                              formatTime(v.durationSeconds),
                            _formatWatchedAt(entry.watchedAt),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '删除记录',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => localHistory.remove(v.bvid),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  Widget _buildCloudFeed(ColorScheme colors) => RefreshIndicator(
    onRefresh: () => load(reset: true),
    child: items.isEmpty && !loading
        ? ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.sizeOf(context).height * .5,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isHistory
                            ? Icons.history_rounded
                            : Icons.watch_later_outlined,
                        size: 42,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        error ?? '暂无$title记录',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => load(reset: true),
                          child: const Text('重试'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          )
        : ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: items.length + 1,
            itemBuilder: (_, i) {
              if (i == items.length) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: loading
                        ? const CircularProgressIndicator()
                        : error != null || hasMore
                        ? TextButton(
                            onPressed: () => load(),
                            child: Text(error == null ? '加载更多' : '$error · 重试'),
                          )
                        : Text(
                            '已加载全部$title',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                  ),
                );
              }
              final v = items[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => widget.open(v),
                  child: Row(
                    children: [
                      Artwork(v.cover, width: 112, height: 64),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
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
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (v.owner.isNotEmpty) v.owner,
                                if (v.durationSeconds > 0)
                                  formatTime(v.durationSeconds),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (isHistory && localTab)
            ListenableBuilder(
              listenable: localHistory,
              builder: (_, _) => localHistory.items.isEmpty
                  ? const SizedBox.shrink()
                  : TextButton(
                      onPressed: _clearLocalHistory,
                      child: const Text('清空'),
                    ),
            )
          else
            IconButton(
              tooltip: '刷新',
              onPressed: loading ? null : () => load(reset: true),
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (isHistory)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('本机历史'),
                      showCheckmark: false,
                      selected: localTab,
                      onSelected: (_) => setState(() => localTab = true),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('B 站历史'),
                      showCheckmark: false,
                      selected: !localTab,
                      onSelected: (_) {
                        setState(() => localTab = false);
                        if (!cloudLoaded && !loading) {
                          load(reset: true);
                        }
                      },
                    ),
                  ],
                ),
              ),
            Expanded(
              child: isHistory && localTab
                  ? _buildLocalHistory(colors)
                  : _buildCloudFeed(colors),
            ),
            widget.mini,
          ],
        ),
      ),
    );
  }
}
