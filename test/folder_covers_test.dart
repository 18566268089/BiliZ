import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/folder_covers.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/playlist_library.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const a = Video(bvid: 'a', title: 'a', cover: 'first');
const b = Video(bvid: 'b', title: 'b', cover: 'second');

class _Api extends BiliApi {
  int calls = 0;
  @override
  Future<FavoritePage> favorites(int folder, int page) async {
    calls++;
    return page == 1
        ? const FavoritePage([], true)
        : const FavoritePage([a, b], false);
  }
}

void main() {
  test('Playlist covers follow the first item after move or removal', () {
    final lib = PlaylistLibrary()..add([a, b]);
    final id = lib.create('收藏').id;
    expect(lib.firstCover(id), '');
    lib.move({a.key}, id);
    expect(lib.firstCover(allAudioId), 'first');
    expect(lib.firstCover(id), 'first');
    expect(lib.firstCover(ungroupedId), 'second');
    lib.remove({a.key});
    expect(lib.firstCover(allAudioId), 'second');
    expect(lib.firstCover(id), '');
  });

  test(
    'First valid favorite beats folder cover and is cached until refresh',
    () async {
      final covers = FolderCovers();
      final api = _Api()..uid = 11;
      const folder = FavoriteFolder(3, '收藏', 22, cover: 'old');
      expect(await covers.firstVideo(api, folder), 'first');
      expect(await covers.firstVideo(api, folder), 'first');
      expect(api.calls, 2);
      covers.remember(folder, [b]);
      expect(await covers.firstVideo(api, folder), 'second');
      covers.resetFavorites();
      expect(await covers.firstVideo(api, folder), 'first');
      expect(api.calls, 4);
    },
  );

  testWidgets(
    'Custom covers survive restart, cancellation, account switch and reset',
    (tester) async {
      final files = <String, String>{};
      var cancel = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('bili/covers'),
        (call) async {
          if (call.method == 'list') return files;
          final key = call.arguments as String;
          if (call.method == 'remove') {
            files.remove(key);
            return null;
          }
          return cancel ? null : (files[key] = '/covers/$key.jpg');
        },
      );
      final id = FolderCovers.favorite(1, 11);
      final covers = FolderCovers();
      expect(await covers.update(id, remove: false), true);
      final fresh = FolderCovers();
      await fresh.restore();
      expect(fresh.path(id), isNotNull);
      expect(fresh.path(FolderCovers.favorite(2, 11)), isNull);
      expect(fresh.path(FolderCovers.playlist('11')), isNull);
      cancel = true;
      expect(await fresh.update(id, remove: false), false);
      expect(fresh.path(id), covers.path(id));
      expect(await fresh.update(id, remove: true), true);
      expect(fresh.path(id), isNull);
      expect(files, isEmpty);
    },
  );
}
