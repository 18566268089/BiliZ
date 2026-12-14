import 'dart:convert';

import 'package:bili_audio/models.dart';
import 'package:bili_audio/playlist_library.dart';
import 'package:flutter_test/flutter_test.dart';

const a = Video(bvid: 'a', title: 'A', cid: 1);
const part = Video(bvid: 'a', title: 'A2', cid: 2);
const b = Video(bvid: 'b', title: 'B', cid: 3);

void main() {
  test('legacy library migrates without loss or duplicate parts', () {
    final library = PlaylistLibrary.decode(
      jsonEncode([a, a, part, b].map((v) => v.toJson()).toList()),
    );
    expect(library.count(allAudioId), 3);
    expect(library.count(ungroupedId), 3);
    expect(library.groups, isEmpty);
    expect(library.tracks.map((v) => v.key), [a.key, part.key, b.key]);
  });

  test('group moves, deduplication, and live queue snapshot independence', () {
    final library = PlaylistLibrary()..add([a, part, b]);
    final first = library.create('音乐');
    final other = library.create('播客');
    expect(library.move({a.key, part.key}, first.id), 2);
    final playback = library.inGroup(first.id);
    expect(library.move({a.key, b.key}, other.id), 2);
    expect(library.move({a.key}, other.id), 0);
    library.add([a, b]);
    expect(library.count(allAudioId), 3);
    expect(library.count(ungroupedId), 0);
    expect(library.inGroup(other.id).map((v) => v.key), [a.key, b.key]);
    expect(library.inGroup(first.id).single.key, part.key);
    // Moving or deleting a group never changes an already selected queue.
    expect(playback.map((v) => v.key), [a.key, part.key]);
    library.deleteGroup(first.id);
    expect(library.inGroup(ungroupedId).single.key, part.key);
    expect(playback.length, 2);
  });

  test('create, rename, group persistence, and deletion preserve audio', () {
    final library = PlaylistLibrary()..add([a, part, b]);
    final group = library.create('  Music  ');
    final empty = library.create('Empty');
    expect(group.name, 'Music');
    expect(library.validateName('music'), isNotNull);
    expect(library.validateName('未分组'), isNotNull);
    expect(library.validateName('  '), isNotNull);
    expect(library.validateName('Music', excluding: group.id), isNull);
    library.rename(group.id, '歌曲');
    library.move({part.key}, group.id);
    final restored = PlaylistLibrary.decode(library.encode());
    expect(restored.groups.map((g) => g.name), ['歌曲', 'Empty']);
    expect(restored.groupOf(part.key), group.id);
    expect(restored.count(empty.id), 0);
    expect(restored.create('新分组').id, isNot(group.id));
    restored.deleteGroup(group.id);
    expect(restored.count(ungroupedId), 3);
    expect(restored.count(allAudioId), 3);
    restored.remove({part.key});
    expect(restored.count(allAudioId), 2);
    expect(PlaylistLibrary.decode(restored.encode()).count(allAudioId), 2);
  });

  test('unknown and system group targets cannot corrupt membership', () {
    final library = PlaylistLibrary()..add([a]);
    final group = library.create('测试');
    expect(
      () => library.move({a.key}, allAudioId),
      throwsA(isA<BiliException>()),
    );
    expect(library.move({'unknown'}, group.id), 0);
    library.move({a.key}, group.id);
    library.remove({a.key});
    expect(library.count(group.id), 0);
    library.add([a]);
    expect(library.groupOf(a.key), ungroupedId);
  });
}
