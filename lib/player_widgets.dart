import 'lyric_view.dart';
import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import 'player.dart';
import 'media_status.dart';
import 'ui_components.dart';

bool _loading(PlaybackState state) =>
    state.processingState == AudioProcessingState.loading ||
    state.processingState == AudioProcessingState.buffering;

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.player, this.onOpen});
  final BiliPlayer player;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: player.mediaItem,
    initialData: player.mediaItem.value,
    builder: (_, media) {
      final item = player.inAppItem(media.data);
      final idle = item == null;
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
        child: Material(
          color: idle
              ? Theme.of(context).colorScheme.surface
              : Theme.of(context).colorScheme.primaryContainer,
          elevation: 1,
          shadowColor: const Color(0x20242A40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: BorderSide(
              color: idle
                  ? Theme.of(context).colorScheme.outlineVariant
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 69,
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 6, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: onOpen,
                            onLongPress: () => showMediaStatus(context, player),
                            borderRadius: BorderRadius.circular(10),
                            child: Row(
                              children: [
                                Artwork(
                                  item?.artUri?.toString() ?? '',
                                  width: 44,
                                  height: 44,
                                  radius: 10,
                                  neutral: idle,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item?.title ?? '暂无播放',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        idle ? '从收藏中添加音频' : (item.artist ?? ''),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: idle
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant
                                              : Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        StreamBuilder<List<MediaItem>>(
                          stream: player.queue,
                          initialData: player.queue.value,
                          builder: (_, queue) => StreamBuilder<PlaybackState>(
                            stream: player.playbackState,
                            initialData: player.playbackState.value,
                            builder: (_, state) {
                              final value =
                                  state.data ?? player.playbackState.value;
                              final enabled = queue.data?.isNotEmpty == true;
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _PlayButton(
                                    player: player,
                                    state: value,
                                    enabled: enabled,
                                    size: 38,
                                  ),
                                  IconButton(
                                    onPressed: enabled
                                        ? player.skipToNext
                                        : null,
                                    tooltip: '下一首',
                                    icon: const Icon(
                                      Icons.skip_next_rounded,
                                      size: 24,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                StreamBuilder<Duration>(
                  stream: idle ? null : AudioService.position,
                  builder: (_, position) {
                    final total = item?.duration?.inMilliseconds ?? 0;
                    final ratio = total > 0
                        ? ((position.data?.inMilliseconds ?? 0) / total)
                              .clamp(0.0, 1.0)
                              .toDouble()
                        : 0.0;
                    return LinearProgressIndicator(
                      value: ratio,
                      minHeight: 3,
                      color: Theme.of(context).colorScheme.primary,
                      backgroundColor: idle
                          ? Theme.of(context).colorScheme.outlineVariant
                          : Theme.of(context).colorScheme.outlineVariant,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.player,
    required this.state,
    required this.enabled,
    required this.size,
  });
  final BiliPlayer player;
  final PlaybackState state;
  final bool enabled;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: IconButton.filled(
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        disabledBackgroundColor: Theme.of(context).colorScheme.outlineVariant,
        disabledForegroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      tooltip: state.playing ? '暂停' : '播放',
      onPressed: enabled && !_loading(state)
          ? () => state.playing ? player.pause() : player.play()
          : null,
      icon: _loading(state)
          ? SizedBox(
              width: size * .43,
              height: size * .43,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.primary,
              ),
            )
          : Icon(
              state.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: size * .62,
            ),
    ),
  );
}

class FullPlayer extends StatelessWidget {
  const FullPlayer({super.key, required this.player, this.onVideo});
  final VoidCallback? onVideo;
  final BiliPlayer player;

  Future<void> cycleRepeat() => player.setRepeatMode(switch (player.repeat) {
    AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
    AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
    _ => AudioServiceRepeatMode.none,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: StreamBuilder<MediaItem?>(
            stream: player.mediaItem,
            initialData: player.mediaItem.value,
            builder: (_, itemSnapshot) {
              final item = player.inAppItem(itemSnapshot.data);
              return StreamBuilder<List<MediaItem>>(
                stream: player.queue,
                initialData: player.queue.value,
                builder: (_, queueSnapshot) {
                  final enabled = queueSnapshot.data?.isNotEmpty == true;
                  return PlayerPages(
                    onVideo: onVideo,
                    player: player,
                    item: item,
                    controls: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SeekBar(player: player, item: item),
                        const SizedBox(height: 12),
                        StreamBuilder<PlaybackState>(
                          stream: player.playbackState,
                          initialData: player.playbackState.value,
                          builder: (_, stateSnapshot) {
                            final state =
                                stateSnapshot.data ??
                                player.playbackState.value;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  tooltip: '随机播放',
                                  onPressed: enabled
                                      ? () => player.setShuffleMode(
                                          player.shuffle
                                              ? AudioServiceShuffleMode.none
                                              : AudioServiceShuffleMode.all,
                                        )
                                      : null,
                                  color: player.shuffle
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                  icon: const Icon(Icons.shuffle_rounded),
                                ),
                                IconButton(
                                  tooltip: '上一首',
                                  onPressed: enabled
                                      ? player.skipToPrevious
                                      : null,
                                  icon: const Icon(
                                    Icons.skip_previous_rounded,
                                    size: 29,
                                  ),
                                ),
                                _PlayButton(
                                  player: player,
                                  state: state,
                                  enabled: enabled,
                                  size: 64,
                                ),
                                IconButton(
                                  tooltip: '下一首',
                                  onPressed: enabled ? player.skipToNext : null,
                                  icon: const Icon(
                                    Icons.skip_next_rounded,
                                    size: 29,
                                  ),
                                ),
                                IconButton(
                                  tooltip:
                                      '循环：${player.repeat == AudioServiceRepeatMode.none
                                          ? '关闭'
                                          : player.repeat == AudioServiceRepeatMode.one
                                          ? '单曲'
                                          : '列表'}',
                                  onPressed: enabled ? cycleRepeat : null,
                                  color:
                                      player.repeat ==
                                          AudioServiceRepeatMode.none
                                      ? Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant
                                      : Theme.of(context).colorScheme.primary,
                                  icon: Icon(
                                    player.repeat == AudioServiceRepeatMode.one
                                        ? Icons.repeat_one_rounded
                                        : Icons.repeat_rounded,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 22),
                        Material(
                          color: Theme.of(context).colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            onTap: () => Navigator.pop(context, true),
                            leading: Icon(
                              Icons.queue_music_rounded,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            title: Text(
                              '播放队列 · ${queueSnapshot.data?.length ?? 0} 首',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}

enum _LyricAction { importLyrics, adjust, edit }

class PlayerPages extends StatefulWidget {
  final VoidCallback? onVideo;
  const PlayerPages({
    this.onVideo,
    super.key,
    required this.player,
    required this.item,
    required this.controls,
  });
  final BiliPlayer player;
  final MediaItem? item;
  final Widget controls;
  @override
  State<PlayerPages> createState() => _PagesState();
}

class _PagesState extends State<PlayerPages> {
  bool lyrics = false;
  final pages = PageController(keepPage: false);
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  var pane = GlobalKey<LyricPaneState>();
  @override
  void didUpdateWidget(PlayerPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item?.id != widget.item?.id) {
      pane = GlobalKey<LyricPaneState>();
    }
  }

  Future<void> _openSleepTimer() async {
    final current = widget.player.sleepTimer.value;
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text(
                '睡眠定时关闭',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            for (final (value, label) in [
              (0, '关闭定时'),
              (15, '15 分钟后暂停'),
              (30, '30 分钟后暂停'),
              (60, '60 分钟后暂停'),
              (-1, '播完当前曲目后暂停'),
            ])
              ListTile(
                title: Text(label),
                trailing:
                    (value == 0 && !current.active) ||
                        (value == -1 && current.afterTrack)
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, value),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 0) {
      widget.player.cancelSleepTimer();
    } else if (choice == -1) {
      widget.player.setSleepAfterTrack();
    } else {
      widget.player.setSleepMinutes(choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return LayoutBuilder(
      builder: (_, box) {
        final content = Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '收起播放器',
                  icon: const Icon(Icons.keyboard_arrow_down, size: 30),
                  onPressed: () => Navigator.pop(context, false),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        lyrics ? '歌词' : '正在播放',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        (lyrics ? item?.title : item?.album) ?? '我的播放列表',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                ValueListenableBuilder<SleepTimerState>(
                  valueListenable: widget.player.sleepTimer,
                  builder: (context, timerState, _) {
                    final active = timerState.active;
                    final label = timerState.afterTrack
                        ? '本首'
                        : '${(timerState.remaining.inSeconds + 59) ~/ 60}m';
                    return IconButton(
                      tooltip: active ? '睡眠定时（$label）' : '睡眠定时',
                      onPressed: _openSleepTimer,
                      icon: active
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bedtime_rounded,
                                  size: 20,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ],
                            )
                          : const Icon(Icons.bedtime_outlined, size: 22),
                    );
                  },
                ),
                PopupMenuButton<_LyricAction>(
                  key: ValueKey(item?.id),
                  enabled: item != null,
                  tooltip: '歌词选项',
                  icon: const Icon(Icons.more_horiz, size: 26),
                  position: PopupMenuPosition.under,
                  color: Theme.of(context).colorScheme.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  constraints: const BoxConstraints(minWidth: 180),
                  itemBuilder: (_) {
                    final state = pane.currentState;
                    final doc = state?.doc;
                    return [
                      for (final (action, icon, label, enabled) in [
                        (
                          _LyricAction.importLyrics,
                          Icons.download_outlined,
                          '导入歌词',
                          state?.ready == true,
                        ),
                        (
                          _LyricAction.adjust,
                          Icons.schedule,
                          '时间调整',
                          doc?.timed == true,
                        ),
                        (
                          _LyricAction.edit,
                          Icons.edit_outlined,
                          '编辑歌词',
                          doc != null,
                        ),
                      ]) ...[
                        if (action != _LyricAction.importLyrics)
                          const PopupMenuDivider(height: 1),
                        PopupMenuItem(
                          value: action,
                          enabled: enabled,
                          height: 54,
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 21,
                                color: enabled
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Theme.of(context).disabledColor,
                              ),
                              const SizedBox(width: 14),
                              Text(label),
                            ],
                          ),
                        ),
                      ],
                    ];
                  },
                  onSelected: (action) {
                    final state = pane.currentState;
                    if (state == null ||
                        !state.ready ||
                        state.target.id != item?.id ||
                        widget.item?.id != item?.id) {
                      return;
                    }
                    final doc = state.doc;
                    pages.jumpToPage(1);
                    switch (action) {
                      case _LyricAction.importLyrics:
                        state.choose();
                      case _LyricAction.adjust:
                        if (doc?.timed == true) state.adjust();
                      case _LyricAction.edit:
                        if (doc != null) state.edit(doc);
                    }
                  },
                ),
              ],
            ),
            Expanded(
              child: PageView(
                controller: pages,
                allowImplicitScrolling: true,
                onPageChanged: (index) => setState(() => lyrics = index == 1),
                children: [
                  LayoutBuilder(
                    builder: (_, area) {
                      final size = (area.maxHeight - 130)
                          .clamp(80.0, 285.0)
                          .clamp(0.0, area.maxWidth - 56)
                          .toDouble();
                      return Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Artwork(
                                  item?.artUri?.toString() ?? '',
                                  width: size,
                                  height: size,
                                  radius: 23,
                                  neutral: item == null,
                                ),
                              ),
                              const SizedBox(height: 22),
                              Text(
                                item?.title ?? '暂无播放',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item?.artist ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  if (item != null && widget.onVideo != null)
                                    TextButton.icon(
                                      onPressed: widget.onVideo,
                                      icon: const Icon(
                                        Icons.ondemand_video_rounded,
                                        size: 17,
                                      ),
                                      label: const Text('返回视频'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  if (item == null)
                    const Center(child: Text('暂无播放'))
                  else
                    LyricPane(key: pane, player: widget.player, item: item),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: widget.controls,
            ),
          ],
        );
        return box.maxHeight < 560
            ? SingleChildScrollView(
                child: SizedBox(height: 620, child: content),
              )
            : content;
      },
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.player, required this.item});
  final BiliPlayer player;
  final MediaItem? item;
  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? dragging;
  @override
  void didUpdateWidget(covariant _SeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item?.id != oldWidget.item?.id) dragging = null;
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
    stream: AudioService.position,
    builder: (_, snapshot) {
      final total = widget.item?.duration?.inMilliseconds.toDouble() ?? 0;
      final value = (dragging ?? snapshot.data?.inMilliseconds.toDouble() ?? 0)
          .clamp(0.0, total)
          .toDouble();
      return Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              activeTrackColor: Theme.of(context).colorScheme.primary,
              inactiveTrackColor: Theme.of(context).colorScheme.outlineVariant,
              thumbColor: Theme.of(context).colorScheme.primary,
            ),
            child: Slider(
              value: value,
              max: total > 0 ? total : 1,
              onChanged: total > 0 ? (v) => setState(() => dragging = v) : null,
              onChangeEnd: total > 0
                  ? (v) async {
                      try {
                        await widget.player.seek(
                          Duration(milliseconds: v.round()),
                        );
                      } finally {
                        if (mounted) setState(() => dragging = null);
                      }
                    }
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatTime(value ~/ 1000),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                Text(
                  formatTime(total ~/ 1000),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
