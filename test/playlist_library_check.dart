// Run directly with Dart when the Flutter tester's localhost connection is
// unavailable (e.g. inside a restricted Windows execution environment).
import 'dart:convert';
import 'dart:io';

import 'package:bili_audio/models.dart';
import 'package:bili_audio/playlist_library.dart';

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

void main() {
  const first = Video(bvid: 'a', title: 'A', cid: 1);
  const second = Video(bvid: 'a', title: 'A', cid: 2);
  const third = Video(bvid: 'b', title: 'B', cid: 3);
  final library = PlaylistLibrary.decode(
    jsonEncode([first, first, second, third].map((v) => v.toJson()).toList()),
  );
  check(library.count(ungroupedId) == 3, 'Legacy migration and dedup');
  final a = library.create('Music');
  final b = library.create('Talk');
  check(library.validateName('music') != null, 'Duplicate names');
  check(library.validateName('未分组') != null, 'Reserved name');
  check(library.move({first.key, second.key}, a.id) == 2, 'Batch move');
  final activeQueue = library.inGroup(a.id);
  library.move({first.key, third.key}, b.id);
  library.add([first, second, third]);
  check(library.count(allAudioId) == 3, 'No duplicate audio');
  check(library.count(b.id) == 2, 'Group counts');
  check(library.move({third.key}, b.id) == 0, 'Same group no-op');
  library.rename(b.id, '访谈');
  library.deleteGroup(a.id);
  check(library.groupOf(second.key) == ungroupedId, 'Delete preserves audio');
  check(activeQueue.length == 2, 'Live queue is an independent snapshot');
  final restored = PlaylistLibrary.decode(library.encode());
  check(restored.name(b.id) == '访谈', 'Renaming persists');
  check(restored.count(b.id) == 2, 'Membership persists');
  restored.remove({first.key});
  check(restored.count(allAudioId) == 2, 'Remove audio globally');
  restored.add([first]);
  check(restored.groupOf(first.key) == ungroupedId, 'Re-import is ungrouped');
  stdout.writeln(
    'PASS: legacy migration, grouping, name validation, moves, deletion, persistence, live queue isolation, dedup and re-import',
  );
}
