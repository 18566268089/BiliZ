part of 'watch.dart';

extension _WatchDetail on _WatchState {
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
                onPressed: () {
                  expanded = !expanded;
                  redraw();
                },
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
}
