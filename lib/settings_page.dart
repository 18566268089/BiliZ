import 'package:material_ui/material_ui.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'app_settings.dart';
import 'media_status.dart';
import 'player.dart';
import 'playlist_library.dart';
import 'portrait_profile.dart';
import 'portrait_profile_sheet.dart';
import 'ui_components.dart';

Future<void> _save(BuildContext context) async {
  try {
    await settings.save();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('设置保存失败，请检查本机存储')));
    }
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.player,
    required this.account,
    required this.loggedIn,
    required this.onAccount,
    this.groups = const [],
  });
  final BiliPlayer player;
  final String? account;
  final bool loggedIn;
  final VoidCallback onAccount;
  final List<PlaylistGroup> groups;

  Future<void> clearImages(BuildContext context, VoidCallback refresh) async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清理图片缓存？'),
        content: const Text('清除内存图片和播放封面缓存。自定义封面、歌词和播放列表会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清理'),
          ),
        ],
      ),
    );
    if (clear != true) return;
    String message;
    try {
      await DefaultCacheManager().emptyCache();
      PaintingBinding.instance.imageCache.clear();
      message = '图片缓存已清理';
      refresh();
    } catch (_) {
      message = '图片缓存清理失败';
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> select(
    BuildContext context,
    String title,
    List<String> options,
    int selected,
    ValueChanged<int> change,
  ) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 19,
                ),
              ),
            ),
            for (var i = 0; i < options.length; i++)
              ListTile(
                title: Text(
                  options[i],
                  style: title == '歌词字号'
                      ? TextStyle(fontSize: 17 + i * 2)
                      : null,
                ),
                selected: selected == i,
                trailing: selected == i ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    );
    if (choice != null && context.mounted) {
      change(choice);
      await _save(context);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, portraitProfile]),
    builder: (context, _) {
      final c = Theme.of(context).colorScheme;
      Widget section(String title, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 22, 0, 9),
              child: Text(
                title,
                style: TextStyle(fontWeight: FontWeight.bold, color: c.primary),
              ),
            ),
          Material(
            color: c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: c.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 54, endIndent: 16),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      );
      Widget link(
        IconData icon,
        String title,
        String value,
        VoidCallback tap,
      ) => ListTile(
        leading: Icon(icon, size: 21),
        title: Text(title),
        onTap: tap,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title == '主题与配色')
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: CircleAvatar(radius: 7, backgroundColor: c.primary),
              ),
            Text(value, style: TextStyle(color: c.onSurfaceVariant)),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      );
      Widget toggle(
        IconData icon,
        String title,
        bool on,
        ValueChanged<bool> change,
      ) => SwitchListTile(
        secondary: Icon(icon, size: 21),
        title: Text(title),
        value: on,
        onChanged: (v) {
          change(v);
          _save(context);
        },
      );
      return Scaffold(
        appBar: AppBar(title: const Text('设置')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
                children: [
                  section('', [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: c.primaryContainer,
                        child: Icon(Icons.person_outline, color: c.primary),
                      ),
                      title: Text(loggedIn ? account ?? 'B 站账号' : '登录 B 站'),
                      subtitle: Text(loggedIn ? '已登录 B 站' : '登录后浏览收藏夹'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onAccount,
                    ),
                  ]),
                  section('外观', [
                    link(
                      Icons.palette_outlined,
                      '主题与配色',
                      themes[settings.palette].name,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ThemePicker(player: player),
                        ),
                      ),
                    ),
                    link(
                      Icons.brightness_6_outlined,
                      '明暗模式',
                      AppSettings.modes[settings.mode.index],
                      () => select(
                        context,
                        '明暗模式',
                        AppSettings.modes,
                        settings.mode.index,
                        (i) => settings.mode = ThemeMode.values[i],
                      ),
                    ),
                  ]),
                  section('播放', [
                    toggle(
                      Icons.history,
                      '记住播放进度',
                      settings.remember,
                      (v) => settings.remember = v,
                    ),
                    toggle(
                      Icons.headphones_outlined,
                      '耳机断开时暂停',
                      settings.unplug,
                      (v) => settings.unplug = v,
                    ),
                    toggle(
                      Icons.play_circle_outline,
                      '视频后台播放',
                      settings.backgroundPlay,
                      (v) => settings.backgroundPlay = v,
                    ),
                    toggle(
                      Icons.cloud_upload_outlined,
                      '同步观看历史到 B 站',
                      settings.syncHistory,
                      (v) => settings.syncHistory = v,
                    ),
                    link(
                      Icons.tune_rounded,
                      '竖屏推荐画像',
                      portraitProfile.interests.isNotEmpty
                          ? '${portraitProfile.interests.length} 个兴趣词'
                          : portraitProfile.hasSignals
                          ? '已学习偏好'
                          : '未设置',
                      () => showPortraitProfileSheet(context),
                    ),
                    toggle(
                      Icons.graphic_eq,
                      '启动时自动播放',
                      settings.autoplay,
                      (v) => settings.autoplay = v,
                    ),
                  ]),
                  section('通知栏播放器', [
                    link(
                      Icons.visibility_off_outlined,
                      '隐私模式',
                      PrivacyPage.labels[settings.privacy.index],
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PrivacyPage(groups: groups),
                        ),
                      ),
                    ),
                  ]),
                  section('歌词与存储', [
                    link(
                      Icons.lyrics_outlined,
                      '歌词字号',
                      AppSettings.sizes[settings.lyricSize],
                      () => select(
                        context,
                        '歌词字号',
                        AppSettings.sizes,
                        settings.lyricSize,
                        (i) => settings.lyricSize = i,
                      ),
                    ),
                    _CacheTile(
                      onClear: (refresh) => clearImages(context, refresh),
                    ),
                  ]),
                  section('诊断 · BiliZ $versionName', [
                    ListTile(
                      leading: const Icon(Icons.monitor_heart_outlined),
                      title: const Text('通知栏播放器诊断'),
                      subtitle: const Text('检查媒体会话、通知渠道和发布状态'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showMediaStatus(context, player),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key, required this.groups});
  final List<PlaylistGroup> groups;
  static const labels = ['关闭', '始终开启', '智能隐私模式'];

  @override
  Widget build(BuildContext context) {
    final queues = {
      ...builtInQueues,
      for (final group in groups) group.id: group.name,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('隐私模式')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Text('开启后，通知栏和锁屏隐藏封面，标题显示「音频播放中」，作者显示「善良的up主」。应用内正常显示。'),
              ),
              RadioGroup<NotificationPrivacy>(
                groupValue: settings.privacy,
                onChanged: (mode) {
                  if (mode == null) return;
                  settings.privacy = mode;
                  _save(context);
                },
                child: Column(
                  children: [
                    for (final mode in NotificationPrivacy.values)
                      RadioListTile<NotificationPrivacy>(
                        value: mode,
                        title: Text(labels[mode.index]),
                      ),
                  ],
                ),
              ),
              if (settings.privacy == NotificationPrivacy.smart) ...[
                const Divider(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Text('选择要隐藏的播放队列。相同音频从不同队列播放时，跟随播放来源。'),
                ),
                for (final entry in queues.entries)
                  SwitchListTile(
                    title: Text(entry.value),
                    subtitle: builtInQueues.containsKey(entry.key)
                        ? null
                        : const Text('自建分组'),
                    value: settings.privateQueues.contains(entry.key),
                    onChanged: (enabled) {
                      if (enabled) {
                        settings.privateQueues.add(entry.key);
                      } else {
                        settings.privateQueues.remove(entry.key);
                      }
                      _save(context);
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ThemePicker extends StatefulWidget {
  const ThemePicker({super.key, required this.player});
  final BiliPlayer player;
  @override
  State<ThemePicker> createState() => _ThemePickerState();
}

class _ThemePickerState extends State<ThemePicker> {
  int selected = settings.palette;
  ThemeMode mode = settings.mode;
  @override
  Widget build(BuildContext context) {
    final dim =
        mode == ThemeMode.dark ||
        mode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final theme = themes[selected].build(dim);
    final c = theme.colorScheme;
    final item = widget.player.inAppItem(widget.player.mediaItem.value);
    return AnimatedTheme(
      data: theme,
      duration: const Duration(milliseconds: 180),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('主题与配色'),
          actions: [
            TextButton(
              onPressed: () async {
                settings.palette = selected;
                settings.mode = mode;
                await _save(context);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('应用'),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      for (final m in ThemeMode.values)
                        ButtonSegment(
                          value: m,
                          label: Text(
                            AppSettings.modes[m.index],
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (v) => setState(() => mode = v.first),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '效果预览',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: c.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Artwork(
                                item?.artUri?.toString() ?? '',
                                width: 64,
                                height: 64,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item?.title ?? '城市晚风',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      item?.artist ?? '晚风电台',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CircleAvatar(
                                backgroundColor: c.primary,
                                child: Icon(
                                  Icons.pause_rounded,
                                  color: c.onPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          LinearProgressIndicator(
                            value: .39,
                            color: c.primary,
                            backgroundColor: c.primaryContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '主题色',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (_, size) {
                      final width = size.maxWidth < 300
                          ? size.maxWidth
                          : (size.maxWidth - 10) / 2;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (int i = 0; i < themes.length; i++)
                            SizedBox(
                              width: width,
                              child: Semantics(
                                selected: i == selected,
                                child: Material(
                                  color: c.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      width: i == selected ? 2 : 1,
                                      color: i == selected
                                          ? c.primary
                                          : c.outlineVariant,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => setState(() => selected = i),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 13,
                                      ),
                                      child: Row(
                                        children: [
                                          Stack(
                                            children: [
                                              CircleAvatar(
                                                radius: 15,
                                                backgroundColor:
                                                    themes[i].light,
                                              ),
                                              Positioned(
                                                bottom: 0,
                                                right: 0,
                                                child: CircleAvatar(
                                                  radius: 8,
                                                  backgroundColor:
                                                      themes[i].dark,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(child: Text(themes[i].name)),
                                          if (selected == i)
                                            Icon(
                                              Icons.check,
                                              color: c.primary,
                                              size: 18,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      '点选预览，点击「应用」保存',
                      style: TextStyle(color: c.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CacheTile extends StatefulWidget {
  const _CacheTile({required this.onClear});
  final ValueChanged<VoidCallback> onClear;
  @override
  State<_CacheTile> createState() => _CacheTileState();
}

class _CacheTileState extends State<_CacheTile> {
  String label = '';
  @override
  void initState() {
    super.initState();
    measure();
  }

  Future<void> measure() async {
    try {
      final bytes = await DefaultCacheManager().store.getCacheSize();
      if (mounted) {
        setState(() => label = '${(bytes / 1048576).toStringAsFixed(1)} MB');
      }
    } catch (_) {
      /* Disk accounting may be unavailable on this platform. */
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.folder_outlined, size: 21),
    title: const Text('清理图片缓存'),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        const Icon(Icons.chevron_right, size: 20),
      ],
    ),
    onTap: () => widget.onClear(measure),
  );
}
