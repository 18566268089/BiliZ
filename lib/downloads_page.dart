import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';
import 'bili_api.dart';
import 'download_manager.dart';
import 'models.dart';
import 'ui_components.dart';

/// Shows a bottom sheet to choose Full Video or Audio-Only offline download.
Future<void> showDownloadSheet(
  BuildContext context, {
  required BiliApi api,
  required Video video,
}) async {
  bool audioOnly = false;
  int quality = settings.videoQuality;
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final colors = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '下载到本地',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  video.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _FormatTile(
                        title: '完整视频',
                        subtitle: '${AppSettings.qualityLabel(quality)} 音画双轨',
                        icon: Icons.download_rounded,
                        selected: !audioOnly,
                        onTap: () => update(() => audioOnly = false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _FormatTile(
                        title: '仅下载音频',
                        subtitle: '省空间 · 离线听歌',
                        icon: Icons.headphones_rounded,
                        selected: audioOnly,
                        onTap: () => update(() => audioOnly = true),
                      ),
                    ),
                  ],
                ),
                if (!audioOnly) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final q in AppSettings.qualities)
                        ChoiceChip(
                          label: Text(q.$2),
                          showCheckmark: false,
                          selected: quality == q.$1,
                          onSelected: (_) => update(() => quality = q.$1),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(audioOnly ? '开始下载音频' : '开始下载视频'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await downloadManager.enqueue(
      api,
      video,
      audioOnly: audioOnly,
      quality: quality,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(audioOnly ? '已加入音频下载队列' : '已加入视频下载队列')),
        );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(e is BiliException ? e.message : '无法开始下载')),
        );
    }
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title, subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primaryContainer : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected ? colors.primary : colors.onSurfaceVariant,
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selected ? colors.primary : colors.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({
    super.key,
    required this.api,
    required this.openVideo,
    required this.playAudio,
    required this.mini,
  });

  final BiliApi api;
  final ValueChanged<DownloadEntry> openVideo;
  final ValueChanged<Video> playAudio;
  final Widget mini;

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  bool showCompleted = true;

  @override
  void initState() {
    super.initState();
    downloadManager.ensureLoaded();
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空所有离线下载？'),
        content: const Text('会删除本机所有已缓存的视频和音频文件，释放存储空间。'),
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
      await downloadManager.clearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: downloadManager,
      builder: (context, _) {
        final done = downloadManager.completed;
        final active = downloadManager.active;
        final list = showCompleted ? done : active;
        return Scaffold(
          appBar: AppBar(
            title: const Text('离线下载'),
            actions: [
              if (downloadManager.entries.isNotEmpty)
                TextButton(
                  onPressed: _confirmClear,
                  child: const Text('清空'),
                ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '已离线缓存 ${done.length} 个文件 · 共 ${formatBytes(downloadManager.totalCompletedBytes)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          active.isEmpty
                              ? '无网络时可直接点击播放已下载的视频与音频'
                              : '支持断点续传 · 最多同时 ${DownloadManager.maxConcurrent} 个任务（运行 ${downloadManager.runningCount} · 排队 ${downloadManager.queuedCount}）',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text('已下载 (${done.length})'),
                        showCheckmark: false,
                        selected: showCompleted,
                        onSelected: (_) => setState(() => showCompleted = true),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text('下载中 (${active.length})'),
                        showCheckmark: false,
                        selected: !showCompleted,
                        onSelected: (_) =>
                            setState(() => showCompleted = false),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.download_for_offline_outlined,
                                size: 42,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                showCompleted ? '暂无已下载内容' : '暂无进行中的下载',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final item = list[i];
                            final isDone =
                                item.status == DownloadStatus.completed;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: colors.outlineVariant),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: isDone
                                    ? () => item.audioOnly
                                          ? widget.playAudio(item.video)
                                          : widget.openVideo(item)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(
                                    children: [
                                      Stack(
                                        children: [
                                          Artwork(
                                            item.video.cover,
                                            width: 104,
                                            height: 62,
                                          ),
                                          Positioned(
                                            left: 4,
                                            top: 4,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 5,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: item.audioOnly
                                                    ? const Color(0xff2169CF)
                                                    : colors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                item.badgeLabel,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.video.label,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            if (isDone)
                                              Text(
                                                '${item.video.owner} · ${formatBytes(item.totalBytes)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                              )
                                            else if (item.status ==
                                                DownloadStatus.failed)
                                              Text(
                                                item.error ?? '下载失败',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: colors.error,
                                                ),
                                              )
                                            else if (item.status ==
                                                DownloadStatus.paused)
                                              Text(
                                                '已暂停 · ${(item.progress * 100).round()}%（支持断点续传）',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                              )
                                            else if (item.status ==
                                                DownloadStatus.queued)
                                              Text(
                                                '排队等待中…',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                              )
                                            else ...[
                                              LinearProgressIndicator(
                                                value: item.totalBytes > 0
                                                    ? item.progress
                                                    : null,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '${(item.progress * 100).round()}% · ${formatBytes(item.speedBytesPerSec.round())}/s',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: colors.primary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (item.status ==
                                              DownloadStatus.downloading ||
                                          item.status == DownloadStatus.queued)
                                        IconButton(
                                          tooltip: '暂停',
                                          icon: const Icon(Icons.pause_rounded),
                                          onPressed: () =>
                                              downloadManager.pause(item.id),
                                        )
                                      else if (item.status ==
                                              DownloadStatus.paused ||
                                          item.status == DownloadStatus.failed)
                                        IconButton(
                                          tooltip:
                                              item.status ==
                                                  DownloadStatus.paused
                                              ? '继续下载'
                                              : '重试',
                                          icon: Icon(
                                            item.status == DownloadStatus.paused
                                                ? Icons.play_arrow_rounded
                                                : Icons.refresh_rounded,
                                          ),
                                          onPressed: () => downloadManager
                                              .resume(widget.api, item.id),
                                        ),
                                      IconButton(
                                        tooltip: isDone ? '删除' : '取消',
                                        icon: Icon(
                                          isDone
                                              ? Icons.delete_outline_rounded
                                              : Icons.close_rounded,
                                        ),
                                        onPressed: () => isDone
                                            ? downloadManager.remove(item.id)
                                            : downloadManager.cancel(item.id),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                widget.mini,
              ],
            ),
          ),
        );
      },
    );
  }
}
