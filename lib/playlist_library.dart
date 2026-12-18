import 'dart:convert';

import 'models.dart';

const allAudioId = 'all';
const ungroupedId = 'ungrouped';
const activeQueueId = 'activeQueue';
const offlineQueueId = 'offline';
const videoQueueId = 'video';

const builtInQueues = {
  allAudioId: '全部音频',
  ungroupedId: '未分组',
  offlineQueueId: '离线音频',
  videoQueueId: '纯音频',
};

class PlaylistGroup {
  const PlaylistGroup(this.id, this.name);
  final String id, name;
}

/// Saved audio and group membership are independent of the live playback queue.
/// Audio identities (BVID + CID) are unique across the entire library.
class PlaylistLibrary {
  final Map<String, Video> _tracks = {};
  final Map<String, PlaylistGroup> _groups = {};
  final Map<String, String> _membership = {};
  int _nextId = 1;

  List<Video> get tracks => List.unmodifiable(_tracks.values);
  List<PlaylistGroup> get groups => List.unmodifiable(_groups.values);

  PlaylistGroup? group(String id) => _groups[id];

  String name(String id) => switch (id) {
    allAudioId => '全部音频',
    ungroupedId => '未分组',
    activeQueueId => '当前播放队列',
    _ => _groups[id]?.name ?? '未分组',
  };

  String groupOf(String key) => _membership[key] ?? ungroupedId;

  List<Video> inGroup(String id) => id == allAudioId
      ? tracks
      : _tracks.values.where((v) => groupOf(v.key) == id).toList();

  String firstCover(String id) {
    for (final track in _tracks.values) {
      if (id == allAudioId || groupOf(track.key) == id) return track.cover;
    }
    return '';
  }

  int count(String id) => id == allAudioId
      ? _tracks.length
      : _tracks.keys.where((key) => groupOf(key) == id).length;

  void add(Iterable<Video> videos) {
    for (final video in videos) {
      _tracks.putIfAbsent(video.key, () => video);
    }
  }

  String? validateName(String value, {String? excluding}) {
    final name = value.trim();
    if (name.isEmpty) return '请输入分组名称';
    if (name.runes.length > 40) return '分组名称不能超过 40 个字符';
    if (['全部音频', '未分组', '当前播放队列'].contains(name) ||
        _groups.values.any(
          (g) =>
              g.id != excluding && g.name.toLowerCase() == name.toLowerCase(),
        )) {
      return '该分组名称已存在';
    }
    return null;
  }

  PlaylistGroup create(String value) {
    final error = validateName(value);
    if (error != null) throw BiliException(error);
    String id;
    do {
      id = 'group-${_nextId++}';
    } while (_groups.containsKey(id));
    final group = PlaylistGroup(id, value.trim());
    _groups[id] = group;
    return group;
  }

  void rename(String id, String value) {
    if (!_groups.containsKey(id)) throw const BiliException('分组不存在');
    final error = validateName(value, excluding: id);
    if (error != null) throw BiliException(error);
    _groups[id] = PlaylistGroup(id, value.trim());
  }

  void deleteGroup(String id) {
    if (_groups.remove(id) == null) return;
    _membership.removeWhere((_, group) => group == id);
  }

  int move(Set<String> keys, String target) {
    if (target != ungroupedId && !_groups.containsKey(target)) {
      throw const BiliException('目标分组不存在');
    }
    var moved = 0;
    for (final key in keys) {
      if (!_tracks.containsKey(key) || groupOf(key) == target) continue;
      if (target == ungroupedId) {
        _membership.remove(key);
      } else {
        _membership[key] = target;
      }
      moved++;
    }
    return moved;
  }

  void remove(Set<String> keys) {
    for (final key in keys) {
      _tracks.remove(key);
      _membership.remove(key);
    }
  }

  String encode() => jsonEncode({
    'tracks': _tracks.values.map((v) => v.toJson()).toList(),
    'groups': _groups.values.map((g) => {'id': g.id, 'name': g.name}).toList(),
    'membership': _membership,
    'nextId': _nextId,
  });

  /// Legacy playlist is a plain JSON array; all existing audio is preserved
  /// and placed in the fixed "ungrouped" entry without manual migration.
  factory PlaylistLibrary.decode(String raw) {
    final data = jsonDecode(raw);
    final library = PlaylistLibrary();
    final List entries = data is List ? data : (data as Map)['tracks'] as List;
    library.add(
      entries.map((e) => Video.fromJson(Map<String, dynamic>.from(e as Map))),
    );
    if (data is Map) {
      final groups = data['groups'] as List? ?? [];
      for (final item in groups) {
        final id = item['id'] as String;
        final name = item['name'] as String;
        if (id.startsWith('group-') &&
            !library._groups.containsKey(id) &&
            library.validateName(name) == null) {
          library._groups[id] = PlaylistGroup(id, name);
        }
      }
      final membership = data['membership'] as Map? ?? {};
      for (final entry in membership.entries) {
        if (library._tracks.containsKey(entry.key) &&
            library._groups.containsKey(entry.value)) {
          library._membership[entry.key as String] = entry.value as String;
        }
      }
      library._nextId = (data['nextId'] as int? ?? 1).clamp(1, 1 << 31);
    }
    return library;
  }

  PlaylistLibrary();
}
