part of 'watch.dart';

extension _PortraitControls on _WatchState {
  Widget avatar(String url) {
    final src = url.replaceFirst('http://', 'https://');
    return CircleAvatar(
      radius: 20,
      foregroundImage: src.startsWith('https://') ? NetworkImage(src) : null,
      child: const Icon(Icons.person_outline),
    );
  }

  Widget touchSurface() => GestureDetector(
    key: const Key('video-gestures'),
    behavior: HitTestBehavior.opaque,
    onTap: () {
      controls = !controls;
      redraw();
    },
    onDoubleTap: doubleTap,
    onLongPressStart: (_) => boost(true),
    onLongPressEnd: (_) => boost(false),
    onLongPressCancel: () => boost(false),
    onVerticalDragStart: portrait ? (_) => dragDistance = 0 : null,
    onVerticalDragUpdate: portrait
        ? (v) => dragDistance += v.primaryDelta ?? 0
        : null,
    onVerticalDragEnd: portrait ? (v) => swipe(v, true) : null,
    onHorizontalDragStart: portrait ? (_) => dragDistance = 0 : null,
    onHorizontalDragUpdate: portrait
        ? (v) => dragDistance += v.primaryDelta ?? 0
        : null,
    onHorizontalDragEnd: portrait ? (v) => swipe(v, false) : null,
  );
  Widget portraitButton(
    String label,
    IconData icon,
    VoidCallback tap, {
    Color color = Colors.white,
  }) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 66,
          height: 70,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: Colors.black45,
                radius: 21,
                child: Icon(icon, size: 25, color: color),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 5, color: Colors.black)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> overlay(Video v) {
    final a = author;
    final fav = membership?.selected.isNotEmpty == true;
    final saved = widget.saved(v);
    final profile = a?.profile;
    final works = a == null || a.total == 0
        ? ''
        : a.detached
        ? '${a.total} 个作品'
        : '作品  ${a.ordinal} / ${a.total}';
    const white = Colors.white;
    const label = TextStyle(
      color: white,
      fontWeight: FontWeight.bold,
      fontSize: 16,
    );
    return [
      const Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black54,
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black87,
                ],
                stops: [0, .22, .55, 1],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 6,
        right: 6,
        top: 0,
        child: Row(
          children: [
            IconButton(
              onPressed: back,
              tooltip: a == null ? '退出竖屏' : '返回推荐',
              icon: const Icon(Icons.arrow_back, color: white),
            ),
            Expanded(
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    a == null ? '推荐' : '作者主页',
                    key: ValueKey(a != null),
                    style: label,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: '推荐画像',
              onPressed: openProfileSheet,
              icon: const Icon(Icons.tune_rounded, color: white),
            ),
            IconButton(
              tooltip: '视频详情',
              onPressed: togglePortrait,
              icon: const Icon(Icons.article_outlined, color: white),
            ),
          ],
        ),
      ),
      if (a != null)
        Positioned(
          top: 54,
          left: 14,
          right: 14,
          child: Material(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: openWorks,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        avatar(profile?.face ?? info!.face),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.entry.owner,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: label,
                              ),
                              Text(
                                [
                                  if (profile != null) '${profile.fans} 粉丝',
                                  if (works.isNotEmpty) works,
                                ].join('  ·  '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Text('作品集', style: TextStyle(color: white)),
                        const Icon(Icons.chevron_right, color: white, size: 18),
                      ],
                    ),
                    if (profile != null && profile.bio.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          profile.bio,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: white, fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      Positioned(
        right: 4,
        bottom: 96,
        child: Column(
          children: [
            portraitButton(
              fav ? '已收藏' : '收藏',
              fav ? Icons.star_rounded : Icons.star_outline_rounded,
              favorite,
              color: fav ? const Color(0xffff79ad) : white,
            ),
            portraitButton(
              '${info!.comments}',
              Icons.chat_bubble_outline,
              showChat,
            ),
            portraitButton(
              saved ? '已加入' : '加入列表',
              saved ? Icons.playlist_add_check : Icons.playlist_add,
              saved ? () => notice(context, '已在播放列表中') : save,
            ),
            portraitButton('只听音频', Icons.headphones, listen),
            if (a == null)
              portraitButton(
                '不感兴趣',
                Icons.thumb_down_off_alt_rounded,
                dislike,
              ),
          ],
        ),
      ),
      Positioned(
        left: 18,
        bottom: 90,
        right: 76,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (a == null)
              InkWell(
                onTap: enterAuthor,
                child: Row(
                  children: [
                    avatar(info!.face),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        v.owner,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: label,
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: white),
                  ],
                ),
              )
            else
              TextButton.icon(
                onPressed: exitAuthor,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white12,
                  foregroundColor: white,
                ),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('返回推荐'),
              ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 210),
              child: Text(
                v.label,
                key: ValueKey(v.key),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: label.copyWith(fontSize: 19),
              ),
            ),
            if (info!.description.isNotEmpty)
              InkWell(
                onTap: () {
                  expanded = !expanded;
                  redraw();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        color: white,
                      ),
                      if (expanded)
                        Expanded(
                          child: Text(
                            info!.description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }
}
