import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bili_api.dart';
import 'models.dart';

class FolderCovers {
  static const _channel = MethodChannel('bili/covers');
  final _revisions = <String, int>{};
  int revision(String id) => _revisions[id] ?? 0;
  final _paths = <String, String>{};
  final _first = <FavoriteFolder, Future<String>>{};
  Future<void> _tail = Future.value();
  int _generation = 0;

  static String favorite(int? uid, int id) => 'favorite/$uid/$id';
  static String playlist(String id) => 'playlist/$id';
  String _hash(String id) => sha256.convert(utf8.encode(id)).toString();
  String? path(String id) => _paths[_hash(id)];

  Future<void> restore() async {
    try {
      _paths.addAll(
        await _channel.invokeMapMethod<String, String>('list') ?? {},
      );
    } on MissingPluginException {
      // No local picker on unsupported hosts.
    } on PlatformException {
      throw const BiliException('本地封面读取失败');
    }
  }

  Future<bool> update(String id, {required bool remove}) async {
    final key = _hash(id);
    final old = _paths[key];
    if (remove && old == null) return false;
    final path = await _channel.invokeMethod<String>(
      remove ? 'remove' : 'pick',
      key,
    );
    if (!remove && path == null) return false;
    if (old != null) await FileImage(File(old)).evict();
    if (remove) {
      _paths.remove(key);
    } else {
      _paths[key] = path!;
    }
    _revisions[id] = revision(id) + 1;
    return true;
  }

  void resetFavorites() {
    _generation++;
    _first.clear();
  }

  void remember(FavoriteFolder folder, List<Video> videos) {
    if (videos.isNotEmpty) _first[folder] = Future.value(videos.first.cover);
  }

  // Fetch only folders built by the lazy viewport, serializing background
  // requests so opening the library does not burst requests at Bilibili.
  Future<String> firstVideo(BiliApi api, FavoriteFolder folder) {
    return _first.putIfAbsent(folder, () {
      final generation = _generation;
      final uid = api.uid;
      final result = _tail.then((_) async {
        try {
          for (var page = 1; page <= (folder.count / 20).ceil(); page++) {
            if (generation != _generation || uid != api.uid) return '';
            final data = await api.favorites(folder.id, page);
            if (data.videos.isNotEmpty) return data.videos.first.cover;
            if (!data.hasMore) break;
          }
        } catch (_) {
          return folder.cover;
        }
        return '';
      });
      _tail = result.then<void>((_) {});
      return result;
    });
  }
}

class FolderArtwork extends StatelessWidget {
  const FolderArtwork({
    super.key,
    required this.path,
    required this.fallback,
    this.remote,
    this.first,
  });
  final String? path, remote;
  final Future<String>? first;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    Widget network(String? value) {
      final url = value?.replaceFirst(RegExp(r'^http://'), 'https://') ?? '';
      if (url.isEmpty) return fallback;
      return Image.network(
        url.startsWith('//') ? 'https:$url' : url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    Widget automatic() => first == null
        ? network(remote)
        : FutureBuilder<String>(
            future: first,
            builder: (_, snapshot) => network(snapshot.data),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.expand(
        child: path == null
            ? automatic()
            : Image.file(
                File(path!),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => automatic(),
              ),
      ),
    );
  }
}

Future<bool?> chooseCover(
  BuildContext context,
  String name,
  bool custom,
) => showModalBottomSheet<bool>(
  context: context,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
          ),
          subtitle: Text(custom ? '当前使用自定义封面，仅保存在本机' : '默认使用第一个视频的封面，空文件夹显示图标'),
        ),
        ListTile(
          leading: Icon(
            Icons.photo_library_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: Text(custom ? '更换封面' : '自定义封面'),
          subtitle: const Text('从手机选择图片'),
          onTap: () => Navigator.pop(ctx, false),
        ),
        if (custom)
          ListTile(
            leading: const Icon(Icons.restore_rounded),
            title: const Text('恢复默认封面'),
            onTap: () => Navigator.pop(ctx, true),
          ),
        ListTile(
          title: const Center(child: Text('取消')),
          onTap: () => Navigator.pop(ctx),
        ),
      ],
    ),
  ),
);
