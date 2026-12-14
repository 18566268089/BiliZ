// Standalone Dart checks: no Flutter engine, device or network required.
import 'dart:io';

import 'package:bili_audio/batch_logic.dart';
import 'package:bili_audio/models.dart';

Video video(String id, {int? cid}) => Video(bvid: id, title: id, cid: cid);

void expect(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  final pager = FavoritePager();
  final requested = <int>[];
  Future<FavoritePage> fetch(int page) async {
    requested.add(page);
    return switch (page) {
      1 => FavoritePage([video('a')], true),
      2 => FavoritePage([], true), // page with no eligible videos
      3 => FavoritePage([video('a'), video('b')], false),
      _ => throw StateError('Unexpected page'),
    };
  }

  await pager.next(fetch);
  final loaded = await pager.complete(fetch, continueLoading: () => true);
  expect(loaded && !pager.hasMore, 'All pages must be loaded');
  expect(
    requested.join(',') == '1,2,3',
    'Empty intermediate page must not stop all-select',
  );
  expect(
    pager.videos.map((v) => v.bvid).join(',') == 'a,b',
    'Duplicate video identities must be removed',
  );
  final interrupted = FavoritePager();
  var running = true;
  final done = await interrupted.complete(
    fetch,
    continueLoading: () => running,
    onPage: () => running = false,
  );
  expect(
    !done && interrupted.hasMore && interrupted.page == 1,
    'Cancelled paging must keep resumable state',
  );

  final imported = await importVideos(
    [video('a'), video('a'), video('b'), video('c')],
    [video('a', cid: 1)],
    (v) async {
      if (v.bvid == 'b') throw const BiliException('unavailable');
      return v.bvid == 'a'
          ? [video('a', cid: 1), video('a', cid: 2)]
          : [video('c', cid: 3)];
    },
    continueLoading: () => true,
  );
  expect(
    imported.added.map((v) => v.key).join(',') == 'a:2,c:3',
    'Multi-part imports must deduplicate by BVID and CID',
  );
  expect(
    imported.duplicates == 1 && imported.failed.single.bvid == 'b',
    'A failed video must not block other videos',
  );
  expect(
    imported.processed == 3 && imported.resolved['a']!.length == 2,
    'Each distinct video resolved once',
  );

  final queue = [
    video('a', cid: 1),
    video('a', cid: 2),
    video('b', cid: 3),
    video('c', cid: 4),
  ];
  final removedEarlier = removeFromQueue(queue, 2, {'a:1', 'a:2'});
  expect(
    !removedEarlier.removedCurrent &&
        removedEarlier.index == 0 &&
        removedEarlier.remaining[0].key == 'b:3',
    'Removing other tracks must preserve current identity',
  );
  final removedCurrent = removeFromQueue(queue, 2, {'b:3', 'c:4'});
  expect(
    removedCurrent.removedCurrent &&
        removedCurrent.index == -1 &&
        removedCurrent.remaining.length == 2,
    'Removing current track must clear active index',
  );
  final removedAll = removeFromQueue(queue, 2, queue.map((v) => v.key).toSet());
  expect(
    removedAll.removedCurrent && removedAll.remaining.isEmpty,
    'Remove all must clear queue',
  );
  stdout.writeln(
    'PASS: full pagination, empty pages, cancellation, duplicate parts, partial failure, current track preservation and remove-all',
  );
}
