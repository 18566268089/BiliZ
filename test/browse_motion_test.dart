import 'package:flutter/services.dart';
import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/browse_motion.dart';
import 'package:bili_audio/home.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/player.dart';
import 'package:bili_audio/playlist_library.dart';
import 'package:bili_audio/player_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Api extends BiliApi {
  @override
  Future<Feed> recommendations(int page) async =>
      (items: <VideoCard>[], popular: false);
  @override
  Future<void> restore() async {
    uid = 1;
  }

  @override
  Future<List<FavoriteFolder>> folders() async => const [
    FavoriteFolder(1, '示例收藏夹', 0),
  ];
}

class _Player extends BaseAudioHandler implements BiliPlayer {
  @override
  void restoreStartup() {}
  @override
  void prepareQueueIfIdle(List<Video> source, {PlaylistLibrary? startup}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  test('layout anchor follows the first visible video', () {
    const rows = BrowseRows(92, 215);
    expect(rows.convertOffset(92 * 11, toGrid: true), 227 * 5);
    expect(rows.convertOffset(227 * 5, toGrid: false), 92 * 10);
  });

  testWidgets('Playlist layout keeps heading and player stationary', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('bili/covers'),
      (call) async => <String, String>{},
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final original = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = original);
    final library = PlaylistLibrary()
      ..create('测试分组')
      ..add(
        List.generate(
          50,
          (i) => Video(bvid: 'video$i', title: '音频 $i', owner: '测试'),
        ),
      );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'playlist_library_v1': library.encode(),
        });
    final audio = _Player();
    await tester.pumpWidget(
      MaterialApp(
        home: Home(api: _Api(), player: audio),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> checkCover(String title) async {
      await tester.longPress(find.text(title));
      await tester.pumpAndSettle();
      expect(find.text('自定义封面'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    }

    final homeHeight = tester.getSize(find.byType(BrowseTabs)).height;
    audio.mediaItem.add(const MediaItem(id: 'demo', title: '测试播放'));
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsNothing);
    expect(tester.getSize(find.byType(BrowseTabs)).height, homeHeight);
    audio.mediaItem.add(null);
    await tester.pumpAndSettle();
    await tester.tap(find.text('收藏').last);
    await tester.pumpAndSettle();
    await checkCover('示例收藏夹');
    final player = tester.getRect(find.byType(MiniPlayer));
    await tester.tap(find.byIcon(Icons.queue_music_rounded).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getRect(find.byType(MiniPlayer)), player);
    await tester.pumpAndSettle();
    await checkCover('全部音频');
    final heading = tester.getRect(find.text('我的分组'));
    for (final mode in ['网格排列', '列表排列', '网格排列']) {
      await tester.tap(find.byTooltip(mode).hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(tester.getRect(find.text('我的分组')), heading);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('我的分组')), heading);
      expect(tester.getRect(find.byType(MiniPlayer)), player);
    }
    await checkCover('测试分组');
    await tester.tap(find.text('全部音频'));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    scroll.position.jumpTo(1012);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('网格排列').hitTestable());
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 1135);
    await tester.tap(find.byTooltip('列表排列').hitTestable());
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 1012);
  });
}
