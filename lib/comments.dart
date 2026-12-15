import 'package:material_ui/material_ui.dart';
import 'community_data.dart';
import 'comment_pictures.dart';
import 'bili_api.dart';
import 'models.dart';

String reason(Object e) => e is BiliException ? e.message : '网络异常，请稍后重试';
void notice(BuildContext c, String s) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(s)));
Future<bool> compose(
  BuildContext context,
  String title,
  Future<void> Function(String) submit, {
  int limit = 1000,
}) async {
  String draft = '';
  bool busy = false;
  String? error;
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.viewInsetsOf(ctx).bottom + 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final text = draft.trim();
                            if (text.isEmpty) {
                              return;
                            }
                            update(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              await submit(text);
                              if (ctx.mounted &&
                                  ModalRoute.of(ctx)!.isCurrent) {
                                Navigator.pop(ctx, true);
                              }
                            } catch (e) {
                              if (ctx.mounted) {
                                update(() {
                                  busy = false;
                                  error = reason(e);
                                });
                              }
                            }
                          },
                    child: Text(busy ? '发送中' : '发送'),
                  ),
                ],
              ),
              TextField(
                onChanged: (s) => draft = s,
                enabled: !busy,
                autofocus: true,
                maxLength: limit,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: title,
                  errorText: error,
                  errorMaxLines: 3,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return result == true;
}

class CommentPage {
  final rows = <Reply>[];
  String? next = '';
  bool loading = false;
  String? error;
}

class Discussion extends ChangeNotifier {
  Discussion(this.api, this.info);
  final BiliApi api;
  final WatchInfo info;
  bool latest = false, closed = false;
  CommentPage main = CommentPage();
  CommentPage? thread;
  Reply? root;
  CommentPage get page => thread ?? main;
  final pending = <int>{};
  @override
  void dispose() {
    closed = true;
    super.dispose();
  }

  Future<void> load() async {
    final p = page;
    if (p.loading || p.next == null || info.aid == 0) {
      return;
    }
    p.loading = true;
    p.error = null;
    notifyListeners();
    try {
      final data = await api.replies(
        info.aid,
        latest: latest,
        offset: p.next!,
        root: root?.id,
      );
      final seen = p.rows.map((r) => r.id).toSet();
      p.rows.addAll(data.rows.where((r) => seen.add(r.id)));
      p.next = data.next;
    } catch (e) {
      p.error = reason(e);
    }
    p.loading = false;
    if (!closed) {
      notifyListeners();
    }
  }

  void sort(bool recent) {
    latest = recent;
    main = CommentPage();
    load();
  }

  void open(Reply r) {
    root = r;
    thread = CommentPage();
    load();
  }

  void back() {
    root = null;
    thread = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (root == null) {
      main = CommentPage();
    } else {
      thread = CommentPage();
    }
    await load();
  }

  Future<void> like(BuildContext context, Reply r) async {
    if (!pending.add(r.id)) {
      return;
    }
    try {
      await api.like(info.aid, r);
      r.liked = !r.liked;
      r.likes += r.liked ? 1 : -1;
    } catch (e) {
      if (context.mounted) {
        notice(context, reason(e));
      }
    } finally {
      pending.remove(r.id);
      if (!closed) {
        notifyListeners();
      }
    }
  }

  Future<void> write(BuildContext context, [Reply? reply]) async {
    final target = reply ?? root;
    final success = await compose(
      context,
      target == null ? '写下你的评论' : '回复 @${target.user}',
      (s) => api.comment(
        info.aid,
        s,
        root: root?.id ?? target?.id,
        parent: target?.id,
      ),
    );
    if (!success || closed) {
      return;
    }
    if (context.mounted) {
      notice(context, '评论已提交');
    }
    if (root == null && target != null) {
      open(target);
    } else {
      if (root == null) {
        latest = true;
      }
      refresh();
    }
  }
}

class Comments extends StatelessWidget {
  const Comments(this.d, this.jump, {super.key, this.close});
  final Discussion d;
  final ValueChanged<int> jump;
  final VoidCallback? close;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: d,
    builder: (context, _) {
      final page = d.page, root = d.root;
      final colors = Theme.of(context).colorScheme;
      return Material(
        color: colors.surface,
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (root != null)
                    IconButton(
                      onPressed: d.back,
                      icon: const Icon(Icons.arrow_back),
                    )
                  else
                    const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      root == null ? '全部评论' : '回复  ${root.count}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (root == null)
                    for (final recent in [false, true])
                      TextButton(
                        onPressed: () => d.sort(recent),
                        style: TextButton.styleFrom(
                          foregroundColor: recent == d.latest
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                        child: Text(recent ? '最新' : '最热'),
                      ),
                  if (close != null)
                    IconButton(onPressed: close, icon: const Icon(Icons.close)),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: d.refresh,
                child: ListView.builder(
                  key: PageStorageKey('${d.info.aid}/${d.latest}/${root?.id}'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: page.rows.length + (root == null ? 1 : 2),
                  itemBuilder: (context, i) {
                    if (i == 0 && root != null) {
                      return tile(context, root);
                    }
                    final index = root == null ? i : i - 1;
                    if (index < page.rows.length) {
                      return tile(context, page.rows[index]);
                    }
                    return Center(
                      child: page.loading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(),
                            )
                          : page.next == null
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                page.rows.isEmpty ? '暂无评论' : '已加载全部评论',
                              ),
                            )
                          : TextButton(
                              onPressed: d.load,
                              child: Text(
                                page.error == null
                                    ? '加载更多'
                                    : '${page.error} · 重试',
                              ),
                            ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () => d.write(context),
                      child: Text(
                        root == null ? '写下你的评论…' : '回复 @${root.user}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
  Widget tile(BuildContext context, Reply r) {
    final c = Theme.of(context).colorScheme;
    final date = DateTime.fromMillisecondsSinceEpoch(r.time * 1000).toString();
    final avatar = r.face.replaceFirst('http://', 'https://');
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 6, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: CircleAvatar(
              radius: 18,
              foregroundImage: avatar.startsWith('https://')
                  ? NetworkImage(avatar)
                  : null,
              child: const Icon(Icons.person_outline, size: 20),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${r.user}${r.mid == d.info.author && r.mid != 0 ? "   UP主" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: r.mid == d.info.author ? c.primary : null,
                            ),
                          ),
                          Text(
                            date.substring(0, 16),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => d.like(context, r),
                      style: TextButton.styleFrom(
                        foregroundColor: r.liked
                            ? c.primary
                            : c.onSurfaceVariant,
                      ),
                      icon: Icon(
                        r.liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                        size: 16,
                      ),
                      label: Text('${r.likes}'),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                if (r.message.trim().isNotEmpty) TimedText(r.message, jump),
                if (r.pictures.isNotEmpty) CommentPictures(r.pictures),
                InkWell(
                  onTap: () => d.write(context, r),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 3,
                    ),
                    child: Text(
                      '回复',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                if (d.root == null && r.count > 0)
                  InkWell(
                    onTap: () => d.open(r),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: c.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (r.children.isNotEmpty)
                            Text(
                              '${r.children.first.user}  ${r.children.first.preview}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          Text(
                            '查看 ${r.count} 条回复  ›',
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 13,
                              height: 1.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const Divider(height: 22),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TimedText extends StatelessWidget {
  const TimedText(this.text, this.jump, {super.key});
  final String text;
  final ValueChanged<int> jump;
  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    text.splitMapJoin(
      RegExp(r'(?<!\d)(?:\d{1,2}:)?\d{1,3}:[0-5]\d(?!\d)'),
      onNonMatch: (s) {
        spans.add(TextSpan(text: s));
        return '';
      },
      onMatch: (m) {
        final label = m[0]!;
        final sec = label
            .split(':')
            .fold<int>(0, (n, v) => 60 * n + int.parse(v));
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: InkWell(
              onTap: () => jump(sec * 1000),
              child: Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );
        return '';
      },
    );
    return Text.rich(
      TextSpan(children: spans),
      style: const TextStyle(fontSize: 15, height: 1.5),
    );
  }
}
