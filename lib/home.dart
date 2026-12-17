import 'discover.dart';
import 'download_manager.dart';
import 'downloads_page.dart';
import 'library_feeds.dart';
import 'watch.dart';
import 'portrait_feed.dart';
import 'settings_page.dart';
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'batch_logic.dart';
import 'browse_motion.dart';
import 'bili_api.dart';
import 'layout_preferences.dart';
import 'folder_covers.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'login.dart';
import 'models.dart';
import 'playlist_library.dart';
import 'player.dart';
import 'player_widgets.dart';
import 'ui_components.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.api, required this.player});
  final BiliApi api;
  final BiliPlayer player;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  BiliApi get api => widget.api;
  BiliPlayer get player => widget.player;
  final covers = FolderCovers();
  final prefs = SharedPreferencesAsync();
  final folderScroll = ScrollController();
  final collectionScroll = ScrollController();
  final queueScroll = ScrollController();
  final groupScroll = ScrollController();
  PlaylistLibrary library = PlaylistLibrary();
  LayoutPreferences layouts = const LayoutPreferences();
  String? playlistScope;
  final Map<String, Set<String>> resolvedParts = {};
  final Set<String> selectedKeys = {};
  List<FavoriteFolder> folders = [];
  FavoriteFolder? folder;
  FavoritePager pager = FavoritePager();
  int tab = 0;
  int homeRefreshToken = 0;
  bool selecting = false;
  bool busy = false, canCancel = false, cancelRequested = false;
  String busyLabel = '';
  String? error;
  StreamSubscription<dynamic>? events;
  StreamSubscription<bool>? notificationClicks;
  bool playerOpen = false;

  void _onAuthChanged() {
    if (!mounted) return;
    setState(() {
      if (api.uid == null) {
        folders = [];
        folder = null;
        if (tab == 1 && selecting) clearSelection();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    api.addListener(_onAuthChanged);
    events = player.customEvent.listen((event) {
      if (event is String) toast(event);
    });
    unawaited(
      restore().then((_) {
        if (!mounted) return;
        notificationClicks = AudioService.notificationClicked.listen((clicked) {
          if (!clicked) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && player.mediaItem.value != null) {
              unawaited(openPlayer());
            }
          });
          WidgetsBinding.instance.scheduleFrame();
        });
      }),
    );
  }

  @override
  void dispose() {
    api.removeListener(_onAuthChanged);
    covers.resetFavorites();
    notificationClicks?.cancel();
    events?.cancel();
    folderScroll.dispose();
    collectionScroll.dispose();
    queueScroll.dispose();
    groupScroll.dispose();
    super.dispose();
  }

  void toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> work(
    String label,
    Future<void> Function() action, {
    bool cancellable = false,
  }) async {
    if (!mounted || busy) return;
    setState(() {
      busy = true;
      canCancel = cancellable;
      cancelRequested = false;
      busyLabel = label;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        error = e is BiliException ? e.message : '操作失败，请检查网络后重试';
        toast(error!);
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          canCancel = false;
          busyLabel = '';
          if (api.uid == null && tab == 1 && selecting) clearSelection();
        });
      }
    }
  }

  void progress(String message) {
    if (mounted) setState(() => busyLabel = message);
  }

  void cancelWork() {
    if (busy && canCancel && !cancelRequested) {
      setState(() {
        cancelRequested = true;
        busyLabel = '正在停止…';
      });
    }
  }

  bool get keepGoing => mounted && !cancelRequested && api.uid != null;

  Future<void> restore() async {
    await work('正在读取收藏…', () async {
      try {
        layouts = LayoutPreferences.restore(
          await prefs.getString(LayoutPreferences.groupsKey),
          await prefs.getString(LayoutPreferences.itemsKey),
        );
      } catch (_) {
        toast('排列设置读取失败，使用默认列表');
      }
      try {
        final raw =
            await prefs.getString('playlist_library_v1') ??
            await prefs.getString('playlist');
        if (raw != null) {
          library = PlaylistLibrary.decode(raw);
          player.prepareQueueIfIdle(library.tracks);
        }
      } catch (_) {
        toast('本地播放列表读取失败');
      }
      try {
        await covers.restore();
      } on BiliException catch (e) {
        toast(e.message);
      }
      try {
        await api.restore();
      } finally {
        if (mounted) player.restoreStartup();
      }
      if (api.uid != null) await loadFolders();
    });
  }

  Future<void> save() =>
      prefs.setString('playlist_library_v1', library.encode());

  bool get groupGrid => layouts.groups == BrowseLayout.grid;
  bool get itemGrid => layouts.items == BrowseLayout.grid;

  Future<void> changeLayout(BrowseArea area, BrowseLayout mode) async {
    if (busy || selecting || layouts.at(area) == mode) return;
    final grid = mode == BrowseLayout.grid;
    // Preserve the first visible item even when the other tab is offstage.
    if (area == BrowseArea.groups) {
      preserveAnchor(folderScroll, grid, folderRows);
      preserveAnchor(groupScroll, grid, playlistRows, prefix: groupsStart);
    } else {
      preserveAnchor(collectionScroll, grid, videoRows);
      preserveAnchor(queueScroll, grid, videoRows);
    }
    setState(() => layouts = layouts.withLayout(area, mode));
    try {
      await prefs.setString(LayoutPreferences.keyFor(area), mode.name);
    } catch (_) {
      toast('排列设置保存失败');
    }
  }

  Widget layoutSwitch(BrowseArea area) => LayoutSwitch(
    layout: layouts.at(area),
    onChanged: busy || selecting ? null : (mode) => changeLayout(area, mode),
  );

  Future<void> login() async {
    if (busy) return;
    final result = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => Login(api: api)));
    if (result == true && mounted) {
      await work('正在读取收藏…', () async {
        folder = null;
        pager = FavoritePager();
        await loadFolders();
      });
    }
  }

  Future<void> account() async {
    if (api.uid == null) {
      await login();
      return;
    }
    final logout = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '我的账号',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(api.name ?? 'B站账号'),
                subtitle: const Text('已登录 B 站'),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.logout),
                  label: const Text('退出登录'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (logout != true || !mounted) return;
    await work('正在退出登录…', () async {
      await player.stop();
      player.index = -1;
      player.mediaItem.add(null);
      await api.logout();
      await CookieManager.instance().deleteAllCookies();
      covers.resetFavorites();
      folders = [];
      folder = null;
      pager = FavoritePager();
      clearSelection();
      resolvedParts.clear();
    });
  }

  Future<void> loadFolders() async {
    final created = await api.folders();
    List<FavoriteFolder> subscribed = const [];
    try {
      subscribed = await api.subscribedFolders();
    } catch (_) {
      /* Keep created folders available if subscribed folders fail. */
    }
    final seen = <int>{for (final f in created) f.id};
    folders = [
      ...created,
      for (final f in subscribed)
        if (seen.add(f.id)) f,
    ];
    covers.resetFavorites();
  }

  void openDownloads() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DownloadsPage(
          api: api,
          openVideo: openVideo,
          playAudio: (video) {
            unawaited(player.playTracks([video], 0, title: '离线音频'));
            openPlayer();
          },
          mini: mini,
        ),
      ),
    );
  }

  void openLibraryFeed(LibraryFeedKind kind) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LibraryFeedPage(
          api: api,
          kind: kind,
          open: (video) => openVideo(
            video,
            entry: kind == LibraryFeedKind.history
                ? FeedEntry.history
                : FeedEntry.home,
          ),
          mini: mini,
        ),
      ),
    );
  }

  Future<void> changeCover(String id, String name) async {
    if (busy) return;
    final remove = await chooseCover(context, name, covers.path(id) != null);
    if (remove == null || !mounted) return;
    await work('正在设置封面…', () async {
      try {
        if (await covers.update(id, remove: remove)) {
          toast(remove ? '已恢复默认封面' : '封面已更新');
        }
      } on PlatformException catch (e) {
        throw BiliException(e.message ?? '封面设置失败');
      }
    });
  }

  Future<void> refreshFolders() => work('正在刷新收藏夹…', () async {
    await loadFolders();
  });

  Future<void> openFolder(FavoriteFolder next) async {
    if (busy) return;
    setState(() {
      folder = next;
      pager = FavoritePager();
      clearSelection();
    });
    if (collectionScroll.hasClients) collectionScroll.jumpTo(0);
    await loadNext();
  }

  Future<void> refreshFolder() async {
    final current = folder;
    if (current == null || busy) return;
    await work('正在刷新视频…', () async {
      final fresh = FavoritePager();
      await fresh.next((page) => api.favorites(current.id, page));
      pager = fresh;
      covers.remember(current, fresh.videos);
      clearSelection();
      if (collectionScroll.hasClients) collectionScroll.jumpTo(0);
    });
  }

  Future<void> loadNext() async {
    final current = folder;
    if (current == null) return;
    await work('正在加载视频…', () async {
      await pager.next((page) => api.favorites(current.id, page));
      covers.remember(current, pager.videos);
    });
  }

  Future<bool> loadAll() async {
    final current = folder;
    if (current == null) return false;
    return pager.complete(
      (page) async {
        if (page > 1) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
        return api.favorites(current.id, page);
      },
      continueLoading: () => keepGoing,
      onPage: () {
        if (!cancelRequested) progress('已读取 ${pager.videos.length} 个可用视频…');
      },
    );
  }

  void clearSelection() {
    selecting = false;
    selectedKeys.clear();
  }

  void beginSelection([String? key]) {
    if (busy) return;
    setState(() {
      selecting = true;
      selectedKeys.clear();
      if (key != null) selectedKeys.add(key);
    });
  }

  void toggleKey(String key) {
    if (busy) return;
    setState(() {
      if (!selectedKeys.add(key)) selectedKeys.remove(key);
    });
  }

  bool get favoritesAllSelected =>
      !pager.hasMore &&
      pager.videos.isNotEmpty &&
      pager.videos.every((v) => selectedKeys.contains(v.bvid));
  List<Video> get visibleTracks => playlistScope == activeQueueId
      ? List.of(player.tracks)
      : library.inGroup(playlistScope ?? allAudioId);

  bool get queueAllSelected =>
      visibleTracks.isNotEmpty &&
      visibleTracks.every((v) => selectedKeys.contains(v.key));

  Future<void> toggleAllFavorites() async {
    if (busy) return;
    if (favoritesAllSelected) {
      setState(selectedKeys.clear);
      return;
    }
    await work('正在读取全部可用视频…', () async {
      if (!await loadAll()) {
        toast('已停止读取，原有选择保留');
        return;
      }
      selectedKeys
        ..clear()
        ..addAll(pager.videos.map((v) => v.bvid));
    }, cancellable: true);
  }

  void toggleAllQueue() {
    if (busy) return;
    setState(() {
      if (queueAllSelected) {
        selectedKeys.clear();
      } else {
        selectedKeys
          ..clear()
          ..addAll(visibleTracks.map((v) => v.key));
      }
    });
  }

  bool isAdded(Video video) {
    final matching = library.tracks.where((v) => v.bvid == video.bvid).toList();
    final present = matching.map((v) => v.key).toSet();
    final known = resolvedParts[video.bvid];
    if (known != null && known.isNotEmpty) return present.containsAll(known);
    final expected = video.partCount > 0
        ? video.partCount
        : matching.fold<int>(
            0,
            (largest, track) =>
                track.partCount > largest ? track.partCount : largest,
          );
    if (expected > 0) return present.length >= expected;
    // Older playlists did not store partCount. A single unlabelled part was
    // the representation of a single-part video in the previous version.
    return matching.length == 1 && matching.single.part.isEmpty;
  }

  Future<void> importSelection({
    Video? single,
    bool entireFolder = false,
  }) async {
    await work('正在准备添加…', () async {
      if (entireFolder && !await loadAll()) {
        toast('已停止读取，尚未添加音频');
        return;
      }
      final wanted = single != null
          ? [single]
          : pager.videos
                .where((v) => entireFolder || selectedKeys.contains(v.bvid))
                .toList();
      if (wanted.isEmpty) {
        toast('没有可添加的视频');
        return;
      }
      final result = await importVideos(
        wanted,
        library.tracks,
        (video) async {
          // Resolve each video sequentially. Avoid unnecessary requests for known complete videos.
          if (resolvedParts.containsKey(video.bvid) && isAdded(video)) {
            return library.tracks.where((v) => v.bvid == video.bvid).toList();
          }
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return api.parts(video);
        },
        continueLoading: () => keepGoing,
        onProgress: (done) {
          if (!cancelRequested) progress('正在添加 $done/${wanted.length}…');
        },
      );
      resolvedParts.addAll(result.resolved);
      if (result.added.isNotEmpty) {
        library.add(result.added);
        player.prepareQueueIfIdle(library.tracks);
        await save();
      }
      if (selecting) {
        // Retain failed and not-yet-processed videos for retry.
        selectedKeys.removeAll(result.resolved.keys);
        if (selectedKeys.isEmpty) clearSelection();
      }
      final prefix = result.processed < wanted.length ? '已停止，' : '';
      final pieces = <String>['$prefix新增 ${result.added.length} 首音频'];
      if (result.duplicates > 0) pieces.add('跳过 ${result.duplicates} 首重复音频');
      if (result.failed.isNotEmpty) {
        pieces.add('${result.failed.length} 个视频添加失败');
        if (wanted.length == 1 && result.firstError != null) {
          pieces.add(result.firstError!);
        }
      }
      toast(pieces.join('，'));
    }, cancellable: single == null);
  }

  Future<void> removeSelected({String? single}) async {
    if (busy) return;
    final keys = single != null ? {single} : Set<String>.from(selectedKeys);
    if (keys.isEmpty) return;
    if (single == null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('移除 ${keys.length} 首音频？'),
          content: const Text('仅从本机播放列表移除，不会删除 B 站收藏。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('移除'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await work('正在更新播放列表…', () async {
      library.remove(keys);
      await player.removeTracks(keys);
      await save();
      clearSelection();
      toast('已移除 ${keys.length} 首音频');
    });
  }

  void openGroup(String id) {
    if (busy) return;
    if (queueScroll.hasClients) queueScroll.jumpTo(0);
    setState(() {
      playlistScope = id;
      clearSelection();
    });
  }

  void backGroup() {
    if (busy) return;
    setState(() {
      if (selecting) {
        clearSelection();
      } else {
        playlistScope = null;
      }
    });
  }

  Future<String?> askGroupName({PlaylistGroup? existing}) async {
    var draft = existing?.name ?? '';
    String? validation;
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) {
          void submit() {
            final error = library.validateName(draft, excluding: existing?.id);
            if (error != null) {
              update(() => validation = error);
            } else {
              Navigator.pop(ctx, draft.trim());
            }
          }

          return AlertDialog(
            title: Text(existing == null ? '新建分组' : '重命名分组'),
            content: TextFormField(
              initialValue: draft,
              autofocus: true,
              maxLength: 40,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => submit(),
              onChanged: (value) {
                draft = value;
                if (validation != null) update(() => validation = null);
              },
              decoration: InputDecoration(
                labelText: '分组名称',
                hintText: '例如：轻音乐',
                errorText: validation,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: submit,
                child: Text(existing == null ? '创建' : '保存'),
              ),
            ],
          );
        },
      ),
    );
    return value;
  }

  Future<String?> createGroup() async {
    if (busy) return null;
    final name = await askGroupName();
    if (name == null || !mounted) return null;
    String? id;
    await work('正在创建分组…', () async {
      final group = library.create(name);
      await save();
      id = group.id;
      toast('已创建「${group.name}」');
    });
    return id;
  }

  Future<void> manageGroup(String action, PlaylistGroup group) async {
    if (busy) return;
    if (action == 'rename') {
      final name = await askGroupName(existing: group);
      if (name == null || !mounted) return;
      await work('正在重命名…', () async {
        library.rename(group.id, name);
        await save();
      });
    } else if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('删除分组？'),
          content: Text(
            '确定删除「${group.name}」？其中 ${library.count(group.id)} 首音频将返回「未分组」。不会删除音频或 B 站收藏。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD65774),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除分组'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await work('正在删除分组…', () async {
        library.deleteGroup(group.id);
        if (playlistScope == group.id) playlistScope = null;
        clearSelection();
        await save();
        try {
          await covers.update(FolderCovers.playlist(group.id), remove: true);
        } on PlatformException {
          toast('分组已删除，本地封面清理失败');
          return;
        }
        toast('已删除分组，音频已返回未分组');
      });
    }
  }

  Future<void> moveSelected({String? single}) async {
    if (busy) return;
    final keys = single == null ? Set<String>.of(selectedKeys) : {single};
    if (keys.isEmpty) return;
    String? target;
    while (true) {
      if (!mounted) return;
      final result = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(
          builder: (_, update) {
            final options = [
              const PlaylistGroup(ungroupedId, '未分组'),
              ...library.groups,
            ];
            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * .74,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '移动到分组',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '已选 ${keys.length} 首音频 · 移动后不会重复添加',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final group in options)
                              Builder(
                                builder: (_) {
                                  final same = keys.every(
                                    (key) => library.groupOf(key) == group.id,
                                  );
                                  final chosen = target == group.id;
                                  return ListTile(
                                    enabled: !same,
                                    selected: chosen,
                                    selectedTileColor: Theme.of(
                                      context,
                                    ).colorScheme.primaryContainer,
                                    selectedColor: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    leading: const Icon(Icons.folder_outlined),
                                    title: Text(group.name),
                                    subtitle: Text(
                                      same
                                          ? '当前分组'
                                          : '${library.count(group.id)} 首音频',
                                    ),
                                    trailing: Icon(
                                      chosen
                                          ? Icons.radio_button_checked_rounded
                                          : Icons
                                                .radio_button_unchecked_rounded,
                                      color: same
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.outlineVariant
                                          : chosen
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                          : Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                    ),
                                    onTap: same
                                        ? null
                                        : () => update(() => target = group.id),
                                  );
                                },
                              ),
                            ListTile(
                              leading: Icon(
                                Icons.add_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              title: Text(
                                '新建分组',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              onTap: () => Navigator.pop(ctx, 'new'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: target == null
                              ? null
                              : () => Navigator.pop(ctx, target),
                          child: Text('移动 ${keys.length} 首'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
      if (!mounted || result == null) return;
      if (result == 'new') {
        final created = await createGroup();
        if (created != null) target = created;
        continue;
      }
      await work('正在移动音频…', () async {
        final count = library.move(keys, result);
        await save();
        clearSelection();
        toast('已移动 $count 首音频至「${library.name(result)}」');
      });
      return;
    }
  }

  void backFolder() {
    if (busy) {
      cancelWork();
      return;
    }
    setState(() {
      if (selecting) {
        clearSelection();
      } else {
        folder = null;
        error = null;
      }
    });
  }

  void selectTab(int next) {
    if (busy) return;
    setState(() {
      if (next == tab) {
        if (selecting) {
          clearSelection();
        } else if (next == 0) {
          homeRefreshToken++;
        } else if (next == 1) {
          folder = null;
          error = null;
        } else if (next == 2) {
          playlistScope = null;
        }
      } else {
        clearSelection();
        tab = next;
      }
    });
  }

  void openSettings() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (ctx) => SettingsPage(
        player: player,
        account: api.name,
        loggedIn: api.uid != null,
        onAccount: () {
          Navigator.pop(ctx);
          account();
        },
      ),
    ),
  );

  Widget get mini => StreamBuilder<MediaItem?>(
    stream: player.mediaItem,
    initialData: player.mediaItem.value,
    builder: (_, state) => state.data == null
        ? const SizedBox.shrink()
        : MiniPlayer(player: player, onOpen: openPlayer),
  );

  Future<void> openVideo(
    Video video, {
    Transfer? resume,
    FeedEntry entry = FeedEntry.home,
    String query = "",
    List<Video>? feed,
    bool portrait = false,
    int page = 0,
  }) async {
    if (busy) {
      return;
    }
    bool changed = false;
    final transfer = await Navigator.push<Transfer>(
      context,
      MaterialPageRoute(
        builder: (_) => Watch(
          feed: feed,
          entry: entry,
          query: query,
          initialPage: page,
          startPortrait: portrait,
          onFavorites: () => changed = true,
          api: api,
          player: player,
          video: video,
          resume: resume,
          saved: (v) => library.tracks.any((t) => t.key == v.key),
          add: (v) async {
            final updated = PlaylistLibrary.decode(library.encode());
            updated.add([v]);
            await prefs.setString('playlist_library_v1', updated.encode());
            if (!mounted) {
              return;
            }
            setState(() => library = updated);
            player.prepareQueueIfIdle(library.tracks);
          },
          remove: (v) async {
            final updated = PlaylistLibrary.decode(library.encode());
            updated.remove({v.key});
            await prefs.setString('playlist_library_v1', updated.encode());
            if (!mounted) {
              return;
            }
            setState(() => library = updated);
            unawaited(player.removeTracks({v.key}));
          },
        ),
      ),
    );
    if (mounted && changed) {
      unawaited(syncFavoriteChanges());
    }
    if (!mounted || transfer == null) {
      return;
    }
    final existing = player.tracks.indexWhere(
      (v) => v.key == transfer.video.key,
    );
    if (existing >= 0) {
      unawaited(
        player.playAt(
          existing,
          position: transfer.position,
          autoplay: transfer.playing,
        ),
      );
    } else {
      unawaited(
        player.playTracks(
          [transfer.video],
          0,
          title: '纯音频',
          position: transfer.position,
          autoplay: transfer.playing,
        ),
      );
    }
    openPlayer();
  }

  Future<void> syncFavoriteChanges() async {
    final account = api.uid;
    final current = folder;
    try {
      final updated = await api.folders();
      if (!mounted || account != api.uid) {
        return;
      }
      setState(() {
        folders = updated;
        covers.resetFavorites();
      });
      if (current != null && folder == current) {
        final fresh = FavoritePager();
        await fresh.next((page) => api.favorites(current.id, page));
        if (mounted && current == folder && account == api.uid) {
          setState(() {
            pager = fresh;
            covers.remember(current, fresh.videos);
          });
        }
      }
    } catch (_) {
      if (mounted) {
        toast('收藏已修改，请手动刷新收藏夹');
      }
    }
  }

  Future<void> openPlayer() async {
    Transfer? back;

    if (busy || playerOpen) return;
    playerOpen = true;
    final showQueue = await Navigator.of(context)
        .push<bool>(
          MaterialPageRoute(
            builder: (ctx) => FullPlayer(
              player: player,
              onVideo: () {
                if (player.index < 0 || player.index >= player.tracks.length) {
                  return;
                }
                back = (
                  video: player.tracks[player.index],
                  position: player.videoPosition,
                  playing: player.playbackState.value.playing,
                );
                unawaited(player.pause());
                Navigator.pop(ctx);
              },
            ),
            fullscreenDialog: true,
          ),
        )
        .whenComplete(() => playerOpen = false);
    if (mounted && back != null) {
      openVideo(back!.video, resume: back);
      return;
    }
    if (showQueue == true && mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      setState(() {
        tab = 2;
        playlistScope = activeQueueId;
        clearSelection();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stack = BrowseTabs(
      index: tab,
      children: [
        Discover(
          key: ValueKey(api.uid),
          api: api,
          open: openVideo,
          onSearchResult: (video, keyword) =>
              openVideo(video, entry: FeedEntry.search, query: keyword),
          onAddPlaylist: (video) async {
            try {
              var target = video;
              if (target.cid == null) {
                final detail = await api.detail(target);
                target = detail.parts.first;
              }
              final updated = PlaylistLibrary.decode(library.encode());
              updated.add([target]);
              await prefs.setString('playlist_library_v1', updated.encode());
              if (!mounted) return;
              setState(() => library = updated);
              player.prepareQueueIfIdle(library.tracks);
              toast('已加入播放列表');
            } catch (e) {
              toast(e is BiliException ? e.message : '加入播放列表失败');
            }
          },
          openFeed: (video, items, page, portrait) =>
              openVideo(video, feed: items, page: page, portrait: portrait),
          openTabFeed: (video, items, page, portrait, topic) => openVideo(
            video,
            feed: items,
            page: page,
            portrait: portrait,
            entry: FeedEntry.tab,
            query: topic,
          ),
          settings: openSettings,
          mini: mini,
          refreshToken: homeRefreshToken,
        ),
        IndexedStack(
          index: folder == null || api.uid == null ? 0 : 1,
          children: [collectionView(), folderView()],
        ),
        queueView(),
      ],
    );
    return PopScope(
      canPop: !busy && !selecting && tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (busy) {
          cancelWork();
        } else if (selecting) {
          setState(clearSelection);
        } else if (tab == 2) {
          if (playlistScope != null) {
            backGroup();
          } else {
            selectTab(0);
          }
        } else if (folder != null && api.uid != null) {
          backFolder();
        } else {
          selectTab(0);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  Expanded(child: stack),
                  if (selecting) bulkBar(),
                  if (tab != 0)
                    MiniPlayer(
                      player: player,
                      onOpen: busy ? null : openPlayer,
                    ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: Theme.of(context).colorScheme.surface,
              indicatorColor: Theme.of(context).colorScheme.primaryContainer,
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  color: states.contains(WidgetState.selected)
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w600
                      : FontWeight.w400,
                  fontSize: 12,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected)
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  size: 24,
                ),
              ),
            ),
            child: NavigationBar(
              height: 64,
              selectedIndex: tab,
              onDestinationSelected: busy ? null : selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: '首页',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bookmark_border_rounded),
                  selectedIcon: Icon(Icons.bookmark_rounded),
                  label: '收藏',
                ),
                NavigationDestination(
                  icon: Icon(Icons.queue_music_rounded),
                  label: '播放列表',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget header({
    required String title,
    String? subtitle,
    VoidCallback? back,
    List<Widget> actions = const [],
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: SizedBox(
      height: 55 + fontExtra * 4,
      child: Row(
        children: [
          if (back != null)
            IconButton(
              onPressed: back,
              tooltip: '返回',
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 21),
            ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: back == null ? 4 : 0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: back == null ? 28 : 23,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );

  Widget progressRule() => SizedBox(
    height: 3,
    child: busy
        ? LinearProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          )
        : null,
  );
  Widget cancelAction() => TextButton(
    onPressed: busy
        ? (canCancel ? cancelWork : null)
        : () => setState(clearSelection),
    child: Text(
      busy && canCancel ? '停止' : '取消',
      style: TextStyle(color: Theme.of(context).colorScheme.primary),
    ),
  );
  Widget empty(
    String message,
    IconData glyph, {
    String? button,
    VoidCallback? onTap,
  }) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          glyph,
          size: 48,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (button != null) ...[
          const SizedBox(height: 12),
          ActionPill(button, onTap: onTap),
        ],
      ],
    ),
  );

  double get fontExtra =>
      (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0.0, 28.0);
  BrowseRows get videoRows =>
      BrowseRows(92 + fontExtra * 4.5, 215 + fontExtra * 3);
  BrowseRows get folderRows =>
      BrowseRows(88 + fontExtra * 3, 154 + fontExtra * 3, gap: 10);
  BrowseRows get playlistRows {
    final row = 72 + fontExtra * 3;
    return BrowseRows(row, row * 2 + 10, gap: 10);
  }

  static const groupHeadingHeight = 62.0;
  double get groupsStart => 8 + playlistRows.tile + 10 + groupHeadingHeight;

  // Two list rows share a grid row. Keep the exact return position until
  // the user scrolls or the scrollable is replaced.
  final _anchors = Expando<({double from, double to, bool grid})>();

  void preserveAnchor(
    ScrollController controller,
    bool grid,
    BrowseRows rows, {
    double prefix = 0,
  }) {
    if (!controller.hasClients) return;
    final position = controller.position;
    final from = position.pixels;
    final last = _anchors[position];
    final double offset;
    if (last != null && last.grid != grid && (last.to - from).abs() < .01) {
      offset = last.from;
    } else if (from > prefix) {
      offset = prefix + rows.convertOffset(from - prefix, toGrid: grid);
    } else {
      _anchors[position] = null;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !controller.positions.contains(position) ||
          !position.hasContentDimensions) {
        return;
      }
      final to = offset.clamp(0.0, position.maxScrollExtent);
      _anchors[position] = (from: from, to: to, grid: grid);
      position.jumpTo(to);
    });
  }

  Widget browseScroll({
    required ScrollController controller,
    required bool grid,
    required int count,
    required IndexedWidgetBuilder builder,
    BrowseRows? rows,
    Widget? footer,
  }) => CustomScrollView(
    controller: controller,
    slivers: [
      BrowseSliver(
        grid: grid,
        count: count,
        builder: builder,
        rows: rows ?? videoRows,
      ),
      if (footer != null)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverToBoxAdapter(child: footer),
        ),
    ],
  );

  Widget favoriteFolderCard(FavoriteFolder item, int i) {
    final id = FolderCovers.favorite(api.uid, item.id);
    final local = covers.path(id);
    final cover = FolderArtwork(
      key: ValueKey((id, covers.revision(id))),
      path: local,
      first: local == null && item.count > 0
          ? covers.firstVideo(api, item)
          : null,
      fallback: LayoutBuilder(
        builder: (_, size) => Artwork(
          '',
          width: size.maxWidth,
          height: size.maxHeight,
          folder: true,
          colorSeed: i,
        ),
      ),
    );
    final onHold = busy ? null : () => changeCover(id, item.title);
    final folderSubtitle = item.subscribed
        ? '${item.count} 个视频 · 订阅'
        : '${item.count} 个视频';
    if (groupGrid) {
      return GroupGridCard(
        title: item.title,
        subtitle: folderSubtitle,
        onTap: busy ? null : () => openFolder(item),
        onLongPress: onHold,
        cover: cover,
      );
    }
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : () => openFolder(item),
        onLongPress: onHold,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(width: 76, height: 64, child: cover),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      folderSubtitle,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget collectionView() => Column(
    children: [
      header(
        title: '收藏',
        actions: [
          if (api.uid != null)
            IconButton(
              onPressed: busy ? null : refreshFolders,
              tooltip: '刷新收藏夹',
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: '离线下载',
            icon: const Icon(Icons.download_for_offline_outlined),
            onPressed: busy ? null : openDownloads,
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: busy ? null : openSettings,
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: IconButton.filledTonal(
              onPressed: busy ? null : account,
              tooltip: api.uid == null ? '登录B站' : '我的账号',
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                foregroundColor: Theme.of(context).colorScheme.primary,
              ),
              icon: const Icon(Icons.person_outline_rounded),
            ),
          ),
        ],
      ),
      progressRule(),
      if (api.uid == null)
        Expanded(
          child: empty(
            busy ? busyLabel : '登录 B 站，浏览你的收藏夹',
            Icons.headphones_rounded,
            button: '登录并读取收藏夹',
            onTap: busy ? null : login,
          ),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '从收藏的视频，发现想听的声音。',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: busy
                          ? null
                          : () => openLibraryFeed(LibraryFeedKind.watchLater),
                      icon: const Icon(Icons.watch_later_outlined, size: 18),
                      label: const Text('稍后再看'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: busy
                          ? null
                          : () => openLibraryFeed(LibraryFeedKind.history),
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: const Text('观看历史'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: downloadManager,
                      builder: (_, _) => FilledButton.tonalIcon(
                        onPressed: busy ? null : openDownloads,
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          downloadManager.completed.isEmpty
                              ? '离线下载'
                              : '下载(${downloadManager.completed.length})',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '我的收藏夹',
                      style: TextStyle(
                        fontSize: 15,
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${folders.length} 个收藏夹',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  layoutSwitch(BrowseArea.groups),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: folders.isEmpty
              ? empty(
                  busy ? busyLabel : (error ?? '暂无收藏夹'),
                  Icons.folder_outlined,
                  button: '刷新收藏',
                  onTap: busy ? null : refreshFolders,
                )
              : browseScroll(
                  controller: folderScroll,
                  grid: groupGrid,
                  count: folders.length,
                  rows: folderRows,
                  builder: (_, i) => favoriteFolderCard(folders[i], i),
                ),
        ),
      ],
    ],
  );

  Widget selectionToolbar({
    required bool all,
    required int count,
    required String total,
    required VoidCallback selectAll,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 4, 20, 10),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Checkbox(
            tristate: true,
            value: all
                ? true
                : count > 0
                ? null
                : false,
            onChanged: busy ? null : (_) => selectAll(),
            activeColor: Theme.of(context).colorScheme.primary,
          ),
          InkWell(
            onTap: busy ? null : selectAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: const Text(
                '全选',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const Spacer(),
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              busy ? busyLabel : '已选 $count/$total',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget folderView() {
    final current = folder;
    if (current == null) return const SizedBox.shrink();
    final activeSelection = tab == 1 && selecting;
    return Column(
      children: [
        header(
          title: activeSelection ? '选择视频' : current.title,
          subtitle:
              '${activeSelection ? '${current.title} · ' : 'B站收藏夹 · '}${pager.hasMore ? current.count : pager.videos.length} 个视频',
          back: backFolder,
          actions: [
            if (activeSelection)
              cancelAction()
            else
              IconButton(
                onPressed: busy ? null : refreshFolder,
                tooltip: '刷新收藏夹',
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
        progressRule(),
        if (activeSelection)
          selectionToolbar(
            all: favoritesAllSelected,
            count: selectedKeys.length,
            total: pager.hasMore ? '…' : '${pager.videos.length}',
            selectAll: toggleAllFavorites,
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (busy)
                    Expanded(
                      child: Text(
                        busyLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (busy && canCancel)
                    TextButton(onPressed: cancelWork, child: const Text('停止'))
                  else ...[
                    ActionPill(
                      '多选',
                      onTap: busy || pager.videos.isEmpty
                          ? null
                          : beginSelection,
                    ),
                    const SizedBox(width: 8),
                    ActionPill(
                      '全部加入',
                      icon: Icons.add_rounded,
                      onTap: busy || (pager.videos.isEmpty && !pager.hasMore)
                          ? null
                          : () => importSelection(entireFolder: true),
                    ),
                    const SizedBox(width: 8),
                    layoutSwitch(BrowseArea.items),
                  ],
                ],
              ),
            ),
          ),
        Expanded(
          child:
              pager.videos.isEmpty && (busy || !pager.hasMore || error != null)
              ? empty(
                  busy ? busyLabel : (error ?? '这个收藏夹还没有可用视频'),
                  Icons.folder_open_rounded,
                  button: error != null ? '重试' : null,
                  onTap: busy ? null : refreshFolder,
                )
              : browseScroll(
                  controller: collectionScroll,
                  grid: itemGrid,
                  count: pager.videos.length,
                  footer: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: pager.hasMore
                          ? OutlinedButton(
                              onPressed: busy ? null : loadNext,
                              child: const Text('加载更多'),
                            )
                          : Text(
                              '已显示全部可用视频',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                    ),
                  ),
                  builder: (_, i) {
                    final video = pager.videos[i];
                    final added = isAdded(video);
                    return videoRow(
                      video,
                      i: i,
                      length: pager.videos.length,
                      selected:
                          activeSelection && selectedKeys.contains(video.bvid),
                      selectionMode: activeSelection,
                      added: added,
                      onTap: busy
                          ? null
                          : activeSelection
                          ? () => toggleKey(video.bvid)
                          : () => openVideo(
                              video,
                              entry: FeedEntry.favorites,
                              feed: List.of(pager.videos),
                            ),
                      onLongPress: busy || activeSelection
                          ? null
                          : () => beginSelection(video.bvid),
                      action: activeSelection
                          ? null
                          : IconButton(
                              tooltip: added ? '已加入播放列表' : '加入播放列表（全部分P）',
                              style: IconButton.styleFrom(
                                backgroundColor: added
                                    ? Theme.of(
                                        context,
                                      ).colorScheme.primaryContainer
                                    : Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                                foregroundColor: added
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                              onPressed: busy
                                  ? null
                                  : () => importSelection(single: video),
                              icon: Icon(
                                added ? Icons.check_rounded : Icons.add_rounded,
                                size: 21,
                              ),
                            ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget playlistGroupRow(
    String id,
    String subtitle,
    IconData glyph,
    Color color,
  ) {
    final key = FolderCovers.playlist(id);
    final onHold = busy ? null : () => changeCover(key, library.name(id));
    final cover = FolderArtwork(
      key: ValueKey((key, covers.revision(key))),
      path: covers.path(key),
      remote: library.firstCover(id),
      fallback: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withValues(alpha: .8), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Icon(
          glyph,
          color: const Color(0xFFFFFFFF),
          size: groupGrid ? 35 : 25,
        ),
      ),
    );
    if (groupGrid) {
      return GroupGridCard(
        title: library.name(id),
        subtitle: '${library.count(id)} 首音频',
        fixed: id == allAudioId || id == ungroupedId,
        onTap: busy ? null : () => openGroup(id),
        onLongPress: onHold,
        cover: cover,
      );
    }
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : () => openGroup(id),
        onLongPress: onHold,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox.square(dimension: 48, child: cover),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      library.name(id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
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
              Icon(
                Icons.chevron_right_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget playlistHome() {
    const colors = [
      Color(0xFFCC83A6),
      Color(0xFF7CAA9C),
      Color(0xFFC3A473),
      Color(0xFF8798BC),
    ];
    final groups = library.groups;
    return Column(
      children: [
        header(
          title: '播放列表',
          subtitle: '${library.count(allAudioId)} 首音频 · ${groups.length} 个自建分组',
          actions: [layoutSwitch(BrowseArea.groups)],
        ),
        progressRule(),
        Expanded(
          child: CustomScrollView(
            controller: groupScroll,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              BrowseSliver(
                grid: groupGrid,
                count: 2,
                rows: playlistRows,
                builder: (_, i) => i == 0
                    ? playlistGroupRow(
                        allAudioId,
                        '${library.count(allAudioId)} 首音频 · 汇总所有分组',
                        Icons.queue_music_rounded,
                        const Color(0xFF8798BC),
                      )
                    : playlistGroupRow(
                        ungroupedId,
                        '${library.count(ungroupedId)} 首音频 · 新增音频默认放入',
                        Icons.folder_outlined,
                        const Color(0xFFA1A7B4),
                      ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  height: groupHeadingHeight,
                  padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '我的分组',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      ActionPill(
                        '新建分组',
                        icon: Icons.add_rounded,
                        onTap: busy ? null : createGroup,
                      ),
                    ],
                  ),
                ),
              ),
              BrowseSliver(
                grid: groupGrid,
                count: groups.length,
                rows: playlistRows,
                builder: (_, i) => playlistGroupRow(
                  groups[i].id,
                  '${library.count(groups[i].id)} 首音频',
                  Icons.folder_outlined,
                  colors[i % colors.length],
                ),
              ),
              if (groups.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    child: Center(
                      child: Text(
                        '还没有自建分组，点击「新建分组」开始整理',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget queueView() {
    final scope = playlistScope;
    if (scope == null) return playlistHome();
    final activeSelection = tab == 2 && selecting;
    final tracks = visibleTracks;
    final group = library.group(scope);
    final name = library.name(scope);
    return Column(
      children: [
        header(
          title: activeSelection ? '选择音频' : name,
          subtitle:
              '${activeSelection
                  ? '$name · '
                  : group != null
                  ? '自建分组 · '
                  : ''}${tracks.length} 首音频',
          back: backGroup,
          actions: [
            if (activeSelection)
              cancelAction()
            else if (group != null)
              PopupMenuButton<String>(
                enabled: !busy,
                tooltip: '分组管理',
                onSelected: (action) => manageGroup(action, group),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('重命名分组')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      '删除分组',
                      style: TextStyle(color: Color(0xFFB84E66)),
                    ),
                  ),
                ],
              ),
          ],
        ),
        progressRule(),
        if (activeSelection)
          selectionToolbar(
            all: queueAllSelected,
            count: selectedKeys.length,
            total: '${tracks.length}',
            selectAll: toggleAllQueue,
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  ActionPill(
                    '播放全部',
                    icon: Icons.play_arrow_rounded,
                    solid: true,
                    onTap: busy || tracks.isEmpty
                        ? null
                        : () => player.playTracks(
                            tracks,
                            0,
                            title: scope == activeQueueId ? null : name,
                          ),
                  ),
                  const Spacer(),
                  ActionPill(
                    '多选',
                    onTap: busy || tracks.isEmpty ? null : beginSelection,
                  ),
                  const SizedBox(width: 8),
                  layoutSwitch(BrowseArea.items),
                ],
              ),
            ),
          ),
        Expanded(
          child: tracks.isEmpty
              ? empty(
                  scope == allAudioId || scope == ungroupedId
                      ? '暂时没有音频，从收藏中添加喜欢的声音'
                      : '这个分组还没有音频，可从其他分组移动',
                  Icons.queue_music_rounded,
                  button: scope == allAudioId || scope == ungroupedId
                      ? '去逛收藏'
                      : '返回分组',
                  onTap: busy
                      ? null
                      : scope == allAudioId || scope == ungroupedId
                      ? () => selectTab(1)
                      : backGroup,
                )
              : StreamBuilder<MediaItem?>(
                  stream: player.mediaItem,
                  initialData: player.mediaItem.value,
                  builder: (_, snapshot) => browseScroll(
                    controller: queueScroll,
                    grid: itemGrid,
                    count: tracks.length,
                    footer: Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          '已显示全部音频',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                    builder: (_, i) {
                      final video = tracks[i];
                      final current = snapshot.data?.id == video.key;
                      return videoRow(
                        video,
                        i: i,
                        length: tracks.length,
                        queue: true,
                        current: current,
                        selectionMode: activeSelection,
                        selected:
                            activeSelection && selectedKeys.contains(video.key),
                        onTap: busy
                            ? null
                            : activeSelection
                            ? () => toggleKey(video.key)
                            : () => player.playTracks(
                                tracks,
                                i,
                                title: scope == activeQueueId ? null : name,
                              ),
                        onLongPress: busy || activeSelection
                            ? null
                            : () => beginSelection(video.key),
                        action: activeSelection
                            ? null
                            : PopupMenuButton<String>(
                                enabled: !busy,
                                tooltip: '音频操作',
                                onSelected: (action) {
                                  if (action == 'move') {
                                    moveSelected(single: video.key);
                                  } else {
                                    removeSelected(single: video.key);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'move',
                                    child: Text('移动分组'),
                                  ),
                                  PopupMenuItem(
                                    value: 'remove',
                                    child: Text('移除音频'),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget videoGridCard(
    Video video, {
    required int i,
    required bool queue,
    required bool current,
    required bool selectionMode,
    required bool selected,
    required bool added,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    Widget? action,
  }) {
    final duration = video.durationSeconds > 0
        ? ' · ${formatTime(video.durationSeconds)}'
        : '';
    return Material(
      color: selected || (current && !selectionMode)
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: selected || current
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    LayoutBuilder(
                      builder: (_, size) => Artwork(
                        video.cover,
                        width: size.maxWidth,
                        height: size.maxHeight,
                        colorSeed: i,
                        radius: 10,
                      ),
                    ),
                    if (selectionMode)
                      Positioned(
                        left: 3,
                        top: 3,
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(9),
                          child: Checkbox(
                            value: selected,
                            visualDensity: VisualDensity.compact,
                            activeColor: Theme.of(context).colorScheme.primary,
                            onChanged: onTap == null ? null : (_) => onTap(),
                          ),
                        ),
                      )
                    else if (queue)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: current
                            ? StreamBuilder<PlaybackState>(
                                stream: player.playbackState,
                                initialData: player.playbackState.value,
                                builder: (_, snapshot) {
                                  final playing =
                                      snapshot.data?.playing ?? false;
                                  return IconButton(
                                    tooltip: playing ? '暂停' : '播放',
                                    style: IconButton.styleFrom(
                                      backgroundColor: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      foregroundColor: Theme.of(
                                        context,
                                      ).colorScheme.onPrimary,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: busy
                                        ? null
                                        : playing
                                        ? player.pause
                                        : player.play,
                                    icon: Icon(
                                      playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                  );
                                },
                              )
                            : IconButton(
                                tooltip: '播放音频',
                                onPressed: onTap,
                                style: IconButton.styleFrom(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.surface,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.play_arrow_rounded),
                              ),
                      )
                    else if (action != null)
                      Positioned(right: 4, bottom: 4, child: action),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                video.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: current && !selectionMode
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${video.owner}$duration${selectionMode && added ? ' · 已加入' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (queue && action != null)
                    action
                  else if (queue && current && selectionMode)
                    Icon(
                      Icons.graphic_eq_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  else
                    const SizedBox(height: 30),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget videoRow(
    Video video, {
    required int i,
    required int length,
    bool queue = false,
    bool current = false,
    bool selectionMode = false,
    bool selected = false,
    bool added = false,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    Widget? action,
  }) {
    if (itemGrid) {
      return videoGridCard(
        video,
        i: i,
        queue: queue,
        current: current,
        selectionMode: selectionMode,
        selected: selected,
        added: added,
        onTap: onTap,
        onLongPress: onLongPress,
        action: action,
      );
    }
    final radius = BorderRadius.vertical(
      top: Radius.circular(i == 0 ? 16 : 0),
      bottom: Radius.circular(i == length - 1 ? 16 : 0),
    );
    final duration = video.durationSeconds > 0
        ? ' · ${formatTime(video.durationSeconds)}'
        : '';
    return Material(
      color: selected || (current && !selectionMode)
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(context).colorScheme.surface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            border: i == length - 1
                ? null
                : Border(
                    bottom: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
          child: Row(
            children: [
              if (selectionMode)
                Checkbox(
                  value: selected,
                  activeColor: Theme.of(context).colorScheme.primary,
                  onChanged: onTap == null ? null : (_) => onTap(),
                  visualDensity: VisualDensity.compact,
                )
              else if (queue)
                SizedBox(
                  width: 22,
                  child: current
                      ? Icon(
                          Icons.graphic_eq_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          size: 18,
                        )
                      : Text(
                          '${i + 1}'.padLeft(2, '0'),
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                          textAlign: TextAlign.center,
                        ),
                ),
              Artwork(
                video.cover,
                width: queue
                    ? 52
                    : selectionMode
                    ? 65
                    : 80,
                height: queue ? 52 : 56,
                radius: 10,
                colorSeed: i,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${video.owner}$duration${selectionMode && added ? ' · 已加入' : ''}',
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
              if (action != null) ...[const SizedBox(width: 5), action],
              if (selectionMode && current)
                Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.graphic_eq,
                    color: Theme.of(context).colorScheme.primary,
                    size: 18,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget bulkBar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
    child: Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  busy
                      ? busyLabel
                      : '已选择 ${selectedKeys.length}${tab == 2 ? ' 首' : ' 个视频'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  tab == 2 ? '选择批量操作' : '已有音频自动跳过',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (tab == 2) ...[
            TextButton(
              onPressed: busy || selectedKeys.isEmpty
                  ? null
                  : () => removeSelected(),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFB84E66),
                backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                padding: const EdgeInsets.symmetric(horizontal: 9),
              ),
              child: const Text('移除'),
            ),
            const SizedBox(width: 6),
          ],
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            onPressed: busy
                ? (canCancel && !cancelRequested ? cancelWork : null)
                : selectedKeys.isEmpty
                ? null
                : tab == 1
                ? () => importSelection()
                : () => moveSelected(),
            icon: Icon(
              busy && canCancel
                  ? Icons.stop_rounded
                  : tab == 2
                  ? Icons.drive_file_move_outline
                  : Icons.playlist_add_rounded,
              size: 19,
            ),
            label: Text(
              busy && canCancel
                  ? '停止'
                  : tab == 2
                  ? '移动分组'
                  : '加入播放列表',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}
