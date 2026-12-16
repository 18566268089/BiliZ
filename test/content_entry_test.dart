import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/discover.dart';
import 'package:bili_audio/library_feeds.dart';
import 'package:bili_audio/local_history.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/portrait_profile.dart';
import 'package:bili_audio/video_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _SearchApi extends BiliApi {
  final List<String> calls = [];
  @override
  Future<SearchPage> search(
    String keyword,
    int page, {
    String order = 'totalrank',
  }) async {
    calls.add('$keyword/$order/$page');
    return (
      items: [
        (
          video: parseWatchLater({
            'list': [
              {
                'bvid': 'BV1$order$page',
                'title': '$keyword-$order',
                'pic': '',
                'owner': {'name': 'UP'},
                'duration': 60,
              },
            ],
          }).first,
          views: 100,
        ),
      ],
      more: false,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    videoProgress.resetForTest();
    localHistory.resetForTest();
  });

  test('parseWatchLater and parseHistoryPage filter valid archive videos', () {
    final later = parseWatchLater({
      'list': [
        {
          'bvid': 'BV1abc',
          'title': '稍后再看视频',
          'pic': 'https://i0.hdslb.com/a.jpg',
          'owner': {'name': '作者A'},
          'cid': 101,
          'duration': 95,
          'videos': 2,
        },
        {'bvid': 'invalid', 'title': '忽略'},
      ],
    });
    expect(later.length, 1);
    expect(later.first.bvid, 'BV1abc');
    expect(later.first.cid, 101);
    expect(later.first.partCount, 2);

    final history = parseHistoryPage({
      'list': [
        {
          'title': '直播间',
          'history': {'business': 'live', 'bvid': 'BV1live'},
        },
        {
          'title': '历史视频',
          'cover': 'https://i0.hdslb.com/h.jpg',
          'author_name': '作者B',
          'duration': 180,
          'history': {'business': 'archive', 'bvid': 'BV1hist', 'cid': 202},
        },
      ],
      'cursor': {'max': 12345, 'view_at': 1700000000},
    });
    expect(history.videos.length, 1);
    expect(history.videos.first.bvid, 'BV1hist');
    expect(history.videos.first.owner, '作者B');
    expect(history.hasMore, isTrue);
    expect(history.max, 12345);
  });

  test('parseStreams respects preferred quality', () {
    final data = {
      'dash': {
        'video': [
          for (final id in [32, 64, 80])
            {'id': id, 'codecs': 'avc1', 'base_url': 'https://v.test/$id'},
        ],
        'audio': [
          {'bandwidth': 128, 'baseUrl': 'https://a.test/128'},
        ],
      },
    };
    expect(parseStreams(data, preferredQn: 32).video.path, '/32');
    expect(parseStreams(data, preferredQn: 64).video.path, '/64');
    expect(parseStreams(data, preferredQn: 80).video.path, '/80');
  });

  test('VideoProgressStore saves mid-video progress and clears near end', () async {
    await videoProgress.save('BV1', cid: 11, ms: 42000, durationMs: 200000);
    final saved = await videoProgress.read('BV1');
    expect(saved?.cid, 11);
    expect(saved?.ms, 42000);

    // Near the end clears saved progress.
    await videoProgress.save('BV1', cid: 11, ms: 197000, durationMs: 200000);
    expect(await videoProgress.read('BV1'), isNull);
  });

  testWidgets('VideoSearch saves search history and switches sort order', (
    tester,
  ) async {
    final api = _SearchApi();
    await tester.pumpWidget(
      MaterialApp(
        home: VideoSearch(
          api: api,
          open: (_) {},
          mini: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '吉他');
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(api.calls, ['吉他/totalrank/1']);

    await tester.tap(find.text('最多播放'));
    await tester.pumpAndSettle();
    expect(api.calls.last, '吉他/click/1');

    // Clearing input shows saved search history.
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('搜索历史'), findsOneWidget);
    expect(find.text('吉他'), findsOneWidget);
  });

  test('parseBiliSubtitle converts Bilibili JSON CC tracks to Lyrics', () {
    final lyrics = parseBiliSubtitle({
      'body': [
        {'from': 1.25, 'to': 3.5, 'content': '第一句字幕'},
        {'from': 4.0, 'to': 6.0, 'content': '第二句字幕'},
        {'from': 7.0, 'to': 6.0, 'content': '无效时间'},
      ],
    });
    expect(lyrics, isNotNull);
    expect(lyrics!.lines.length, 2);
    expect(lyrics.lines.first.text, '第一句字幕');
    expect(lyrics.lines.first.start, 1250);
    expect(lyrics.lines.first.end, 3500);
  });

  test('PortraitProfile supports dislike, blockCreator, and preferShort', () async {
    final p = PortraitProfile();
    await p.setPreferShort(true);
    await p.blockCreator('广告UP');

    final blockedScore = p.scoreCandidate(
      const Video(bvid: 'BV1', title: '推广', owner: '广告UP', durationSeconds: 60),
    );
    final shortScore = p.scoreCandidate(
      const Video(bvid: 'BV2', title: '短视频', owner: '普通UP', durationSeconds: 90),
    );
    final longScore = p.scoreCandidate(
      const Video(
        bvid: 'BV3',
        title: '超长录播',
        owner: '普通UP',
        durationSeconds: 3600,
      ),
    );
    expect(blockedScore, lessThan(-50));
    expect(shortScore, greaterThan(longScore));

    await p.unblockCreator('广告UP');
    expect(p.isBlockedCreator('广告UP'), isFalse);
  });

  testWidgets('LocalHistoryStore persists and renders in LibraryFeedPage', (
    tester,
  ) async {
    await localHistory.record(
      const Video(bvid: 'BV1a', title: '本机历史测试A', owner: 'UP1'),
      atMs: DateTime.now().millisecondsSinceEpoch,
    );
    await localHistory.record(
      const Video(bvid: 'BV1b', title: '本机历史测试B', owner: 'UP2'),
      atMs: DateTime.now().millisecondsSinceEpoch,
    );
    // Re-recording A moves it to the top without duplicating.
    await localHistory.record(
      const Video(bvid: 'BV1a', title: '本机历史测试A', owner: 'UP1'),
      atMs: DateTime.now().millisecondsSinceEpoch,
    );
    expect(localHistory.items.map((e) => e.video.bvid).toList(), [
      'BV1a',
      'BV1b',
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: LibraryFeedPage(
          api: _SearchApi(),
          kind: LibraryFeedKind.history,
          open: (_) {},
          mini: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('本机历史'), findsOneWidget);
    expect(find.text('B 站历史'), findsOneWidget);
    expect(find.text('本机历史测试A'), findsOneWidget);
    expect(find.text('本机历史测试B'), findsOneWidget);

    await tester.tap(find.byTooltip('删除记录').first);
    await tester.pumpAndSettle();
    expect(find.text('本机历史测试A'), findsNothing);
    expect(find.text('本机历史测试B'), findsOneWidget);
  });
}
