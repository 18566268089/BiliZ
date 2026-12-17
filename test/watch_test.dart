import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/app_settings.dart';
import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/discover.dart';
import 'package:bili_audio/local_history.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/player.dart';
import 'package:bili_audio/portrait_profile.dart';
import 'package:bili_audio/video_progress.dart';
import 'package:bili_audio/watch.dart';
import 'package:bili_audio/community_data.dart';
import 'package:bili_audio/danmaku.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const video = Video(bvid: 'BV1', title: '晚风', cid: 2);

class _Api extends BiliApi {
  String last = '';
  @override
  Future<List<VideoCard>> related(String bvid) async =>
      bvid == 'BV1' ? [(video: second, views: 378)] : [];

  @override
  Future<void> comment(int aid, String text, {int? root, int? parent}) async {
    last = 'comment/$aid/$root/$parent/$text';
  }

  @override
  Future<void> sendBullet(int aid, int cid, int ms, String text) async {
    last = 'bullet/$aid/$cid/$ms/$text';
  }

  @override
  Future<WatchInfo> detail(Video v) async => parseDetail({
    'aid': 55,
    'owner': {'mid': 32, 'name': '海岸来信'},
    'desc': '测试简介正文',
    'stat': {'reply': 2},
    'pages': [
      {'cid': 1, 'part': '上', 'duration': 100},
      {'cid': 2, 'part': '下', 'duration': 200},
    ],
  }, v);
  @override
  Future<ReplyPage> replies(
    int aid, {
    required bool latest,
    String offset = '',
    int? root,
  }) async => (
    rows: [
      Reply({
        'rpid': root == null ? 12 : 13,
        'member': {'uname': '测试用户'},
        'content': {
          'message': root == null ? (latest ? '最新留言' : '01:26 好听') : '回复正文',
        },
        'rcount': root == null ? 1 : 0,
      }),
    ],
    next: null,
  );
  @override
  Future<List<Bullet>> bullets(int aid, int cid, int segment) async => [
    Bullet(86000, '测试弹幕$cid'),
  ];
  @override
  Future<void> like(int aid, Reply item) async {}
  @override
  Future<StreamPair> streams(Video v, {int qn = 64}) async => (
    video: Uri.parse('https://video.test/${v.cid}'),
    audio: Uri.parse('https://audio.test/${v.cid}'),
  );
  @override
  Future<SearchPage> search(
    String keyword,
    int page, {
    String order = 'totalrank',
  }) async => (
    items: [(video: Video(bvid: 'BV$page', title: '$keyword$page'), views: 42)],
    more: page == 1,
  );
}

const second = Video(bvid: 'BV2', title: '下一条推荐');
const third = Video(bvid: 'BV3', title: '作者作品');

class _PortraitApi extends _Api {
  @override
  Future<Feed> popularVideos(int page) async => (items: <VideoCard>[], popular: true);
  @override
  Future<Feed> recommendations(int page) async => (items: <VideoCard>[], popular: false);

  Set<int> chosen = {};
  @override
  Future<Creator> creator(int mid) async => (fans: 53, bio: '你好', face: '');
  @override
  Future<Works> works(int mid, int page, {bool popular = false}) async {
    if (!popular) {
      return (total: 2, dates: [10, 9], views: [1, 2], videos: [video, third]);
    }
    if (page == 1) {
      return (
        total: 60,
        dates: List.filled(30, 1),
        views: List.generate(30, (i) => 100 - i),
        videos: List.generate(
          30,
          (i) => Video(bvid: 'BVhot$i', title: '热门投稿$i'),
        ),
      );
    }
    return (
      total: 60,
      dates: List.filled(30, 1),
      views: List.generate(30, (i) => 50 - i),
      videos: List.generate(
        30,
        (i) => i == 17 ? video : Video(bvid: 'BVb$i', title: '其他投稿$i'),
      ),
    );
  }

  @override
  Future<FolderMembership> membership(int aid) async => (
    folders: [
      const FavoriteFolder(1, '音乐', 1),
      const FavoriteFolder(2, '合集', 1),
    ],
    selected: chosen,
  );
  @override
  Future<void> setMembership(int aid, Set<int> before, Set<int> after) async {
    chosen = Set.of(after);
  }
}

class _Player extends BaseAudioHandler implements BiliPlayer {
  @override
  Future<void> pause() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    portraitProfile.resetForTest();
    videoProgress.resetForTest();
    localHistory.resetForTest();
    settings.backgroundPlay = false;
  });
  test('Settings persist and unauthenticated actions fail locally', () async {
    final api = BiliApi();
    final one = Danmaku(api)
      ..enabled = true
      ..opacity = .65
      ..speed = 1.25;
    one.words.add('剧透');
    one.types.remove(4);
    await one.save();
    one.dispose();
    final two = Danmaku(api);
    await two.restore();
    expect(two.words, contains('剧透'));
    expect(two.types, isNot(contains(4)));
    expect(two.enabled, isTrue);
    expect(two.speed, 1.25);
    expect(two.opacity, .65);
    two.dispose();
    await expectLater(api.comment(1, 'test'), throwsA(isA<BiliException>()));
    await expectLater(
      api.sendBullet(1, 1, 0, 'test'),
      throwsA(isA<BiliException>()),
    );
  });
  test('Decode timed bullets and reject malformed protobuf', () {
    final row = decodeBullets([
      10,
      11,
      16,
      232,
      7,
      24,
      5,
      40,
      42,
      58,
      2,
      65,
      66,
    ]).single;
    expect(row.ms, 1000);
    expect(row.mode, 5);
    expect(row.color, 42);
    expect(row.text, 'AB');
    expect(() => decodeBullets([10, 99, 1]), throwsFormatException);
  });
  test('Reply cursor and last page', () {
    expect(
      parseReplyPage(
        {
          'cursor': {
            'pagination_reply': {'next_offset': 'A'},
          },
        },
        '',
        false,
      ).next,
      'A',
    );
    expect(
      parseReplyPage(
        {
          'cursor': {
            'is_end': true,
            'pagination_reply': {'next_offset': 'B'},
          },
        },
        'A',
        false,
      ).next,
      isNull,
    );
    expect(
      parseReplyPage(
        {
          'page': {'count': 22, 'size': 20},
          'replies': [
            {'rpid': 33},
          ],
        },
        '1',
        true,
      ).next,
      '2',
    );
  });
  test('Part change drops old comments and applies keyword filter', () async {
    final d = Danmaku(_Api())..enabled = true;
    d.sync(55, 2, 86000, 800000);
    await Future<void>.delayed(Duration.zero);
    expect(d.visible.single.text, '测试弹幕2');
    d.sync(55, 1, 370000, 800000);
    expect(d.visible, isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(d.segment, 2);
    d.words.add('测试');
    expect(d.visible, isEmpty);
    d.dispose();
  });

  test('Search result markup, duration, deduplication and view count', () {
    final cards = parseCards([
      {
        'bvid': 'BV1',
        'title': '<em class="keyword">晚风</em> &amp; 海',
        'duration': '1:02:03',
        'author': 'UP',
        'play': 1000,
      },
      {'bvid': 'BV1'},
      {},
    ]);
    expect(cards.single.video.title, '晚风 & 海');
    expect(cards.single.video.durationSeconds, 3723);
    expect(cards.single.views, 1000);
  });
  test('Select HTTPS AVC and audio from DASH', () {
    final s = parseStreams({
      'dash': {
        'video': [
          for (final id in [32, 64, 80])
            {'id': id, 'codecs': 'avc1', 'base_url': 'https://v.test/$id'},
          {'id': 64, 'codecs': 'av01', 'baseUrl': 'https://v.test/av1'},
        ],
        'audio': [
          {'bandwidth': 64, 'baseUrl': 'https://a.test/64'},
          {'bandwidth': 128, 'baseUrl': 'https://a.test/128'},
        ],
      },
    });
    expect(s.video.path, '/64');
    expect(s.audio.path, '/128');
    expect(() => parseStreams({}), throwsA(isA<BiliException>()));
  });
  testWidgets('Search appends pages and opens the selected video', (
    tester,
  ) async {
    Video? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: VideoSearch(
          api: _Api(),
          open: (v) => opened = v,
          mini: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '晚风');
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();
    expect(find.text('晚风1'), findsOneWidget);
    await tester.tap(find.text('晚风2'));
    expect(opened?.bvid, 'BV2');
  });
  testWidgets('Portrait gestures, author return, favorite and speed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _PortraitApi()..uid = 12;
    final messenger = tester.binding.defaultBinaryMessenger;
    bool playing = false;
    int pos = 0, loadCount = 0;
    final speeds = <bool>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'resize') {
        return call.arguments;
      }
      if (call.method == 'create') {
        final id = call.arguments['id'];
        messenger.setMockMethodCallHandler(MethodChannel('bili/video/$id'), (
          cmd,
        ) async {
          if (cmd.method == 'load') {
            loadCount++;
            pos = cmd.arguments['ms'];
            playing = cmd.arguments['play'];
          }
          if (cmd.method == 'play') {
            playing = true;
          }
          if (cmd.method == 'pause') {
            playing = false;
          }
          if (cmd.method == 'speed') {
            speeds.add(cmd.arguments);
          }
          return {
            'ms': pos,
            'duration': 200000,
            'play': playing,
            'loading': false,
          };
        });
        return 0;
      }
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Watch(
          api: api,
          player: _Player(),
          video: video,
          startPortrait: true,
          feed: const [video, second],
          saved: (_) => false,
          add: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('推荐'), findsOneWidget);
    expect(
      tester.getCenter(find.text('收藏')).dy,
      lessThan(tester.getCenter(find.text('2')).dy),
    );
    final target = find.byKey(const Key('video-gestures'));
    Future<void> drag(double x, double y) async {
      await tester.drag(target, Offset(x, y));
      await tester.pumpAndSettle();
    }

    Future<void> twice() async {
      await tester.tap(target);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await twice();
    expect(playing, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
    await twice();
    expect(playing, isTrue);
    final hold = await tester.startGesture(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 650));
    expect(speeds, [true]);
    await hold.up();
    await tester.pumpAndSettle();
    expect(speeds, [true, false]);
    await tester.tap(find.text('收藏'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('音乐'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认收藏'));
    await tester.pumpAndSettle();
    expect(api.chosen, {1});
    expect(find.text('已收藏'), findsOneWidget);
    await drag(0, -170);
    expect(find.textContaining('下一条推荐'), findsOneWidget);
    await drag(0, 170);
    expect(find.textContaining('晚风'), findsOneWidget);
    pos = 42500;
    await tester.pump(const Duration(milliseconds: 440));
    await tester.pumpAndSettle();
    final loads = loadCount;
    await drag(160, 0);
    expect(find.text('作者主页'), findsNothing);
    await drag(-160, 0);
    expect(find.text('海岸来信 · 作品集 (2)'), findsOneWidget);
    expect(find.byTooltip('定位当前视频'), findsOneWidget);
    await tester.tap(find.byTooltip('定位当前视频'));
    await tester.pumpAndSettle();
    expect(find.text('当前视频').hitTestable(), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('作者主页'), findsOneWidget);
    await twice();
    expect(playing, isFalse);
    await tester.tap(find.text('作品集'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('定位当前视频'), findsNothing);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await twice();
    expect(playing, isTrue);
    await drag(-160, 0);
    expect(find.text('作者主页'), findsOneWidget);
    expect(loadCount, loads);
    await drag(0, -170);
    expect(find.textContaining('作者作品'), findsOneWidget);
    await drag(0, 170);
    expect(find.textContaining('晚风'), findsOneWidget);
    await drag(0, -170);
    await drag(160, 0);
    expect(find.text('推荐'), findsOneWidget);
    expect(pos, 42500);
    await tester.tap(find.byTooltip('视频详情'));
    await tester.pumpAndSettle();
    expect(find.text('测试简介正文'), findsNothing);
    await tester.drag(find.byType(TabBarView), const Offset(-360, 0));
    await tester.pumpAndSettle();
    expect(find.text('最新'), findsOneWidget);
    await tester.drag(find.byType(TabBarView), const Offset(360, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('海岸来信'));
    await tester.pumpAndSettle();
    expect(find.text('53 粉丝'), findsOneWidget);
    expect(find.text('作品集 · 2'), findsOneWidget);
    await tester.tap(find.text('热门视频'));
    await tester.pumpAndSettle();
    expect(find.text('热门投稿0'), findsOneWidget);
    await tester.tap(find.byTooltip('定位当前视频'));
    await tester.pumpAndSettle();
    expect(find.text('当前视频').hitTestable(), findsOneWidget);
    await tester.fling(
      find.byType(CustomScrollView).first,
      const Offset(0, 2400),
      5000,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('最新发布'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('作者作品'));
    await tester.pumpAndSettle();
    expect(find.text('视频详情'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('作者主页'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('creator-link')),
        matching: find.byType(CircleAvatar),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);
    expect(find.byTooltip('定位当前视频'), findsNothing);
    await tester.tap(find.text('当前视频'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('展开简介'));
    await tester.pumpAndSettle();
    expect(find.text('测试简介正文'), findsOneWidget);
    await tester.tap(find.byTooltip('收起简介'));
    await tester.pumpAndSettle();
    expect(find.text('测试简介正文'), findsNothing);
    expect(
      tester.getSize(find.byTooltip('加入播放列表')),
      tester.getSize(find.byTooltip('只听音频')),
    );
    final portraitBtn = find.byTooltip('竖屏播放');
    expect(
      tester.getSize(portraitBtn),
      tester.getSize(find.byTooltip('只听音频')),
    );
    expect(
      tester.getCenter(portraitBtn).dx -
          tester.getCenter(find.byTooltip('只听音频')).dx,
      tester.getCenter(find.byTooltip('只听音频')).dx -
          tester.getCenter(find.byTooltip('加入播放列表')).dx,
    );
    expect(find.byTooltip('下载到本地'), findsOneWidget);
    await tester.ensureVisible(find.text('相关推荐'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('相关推荐')).dy,
      greaterThan(tester.getTopLeft(find.text('热门评论')).dy),
    );
    await tester.ensureVisible(find.text('下一条推荐'));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('相关推荐'));
    await tester.tap(find.text('下一条推荐'));
    await tester.pumpAndSettle();
    expect(playing, isTrue);
    expect(find.textContaining('下一条推荐'), findsOneWidget);
    expect(find.text('暂无相关推荐'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('相关推荐')), before);
    expect(pos, 42500);
    expect(playing, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  for (final play in [false, true]) {
    testWidgets('Audio to video and back on P2, playing=$play', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final messenger = tester.binding.defaultBinaryMessenger;
      Map? loaded;
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
        call,
      ) async {
        if (call.method == 'resize') {
          return call.arguments;
        }
        if (call.method == 'create') {
          final id = call.arguments['id'];
          messenger.setMockMethodCallHandler(MethodChannel('bili/video/$id'), (
            cmd,
          ) async {
            if (cmd.method == 'load') {
              loaded = cmd.arguments;
            }
            return {
              'ms': cmd.method == 'transfer' ? 86555 : 86000,
              'duration': 200000,
              'play': play,
              'loading': false,
            };
          });
          return 0;
        }
        return null;
      });
      Transfer? result;
      final player = _Player();
      final api = _Api();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.push<Transfer>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Watch(
                      api: api,
                      player: player,
                      video: video,
                      saved: (_) => false,
                      add: (_) async {},
                      resume: (
                        video: video,
                        position: const Duration(seconds: 86),
                        playing: play,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('开始'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('开始'));
      await tester.pumpAndSettle();
      expect(loaded?['ms'], 86000);
      expect(loaded?['play'], play);
      expect(loaded?['video'], 'https://video.test/2');
      void verifyBottom() {
        final videoBox = tester.getRect(find.byType(AndroidView));
        final progress = tester.getRect(
          find.byKey(const Key('video-progress')),
        );
        expect(progress.bottom, closeTo(videoBox.bottom, 1));
        expect(videoBox.bottom - progress.center.dy, lessThan(20));
      }

      verifyBottom();
      await tester.tap(find.text('评论 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.thumb_up_outlined).first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.thumb_up), findsOneWidget);
      await tester.tap(find.text('查看 1 条回复  ›'));
      await tester.pumpAndSettle();
      expect(find.text('回复正文'), findsOneWidget);
      await tester.tap(find.text('回复').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '收到');
      await tester.tap(find.text('发送'));
      await tester.pumpAndSettle();
      expect(api.last, 'comment/55/12/13/收到');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('最新'));
      await tester.pumpAndSettle();
      expect(find.text('最新留言'), findsOneWidget);
      await tester.tap(find.text('简介').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('开启弹幕'));
      await tester.pumpAndSettle();
      expect(find.byType(BulletLayer), findsOneWidget);
      await tester.tap(find.text('发条弹幕…'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '晚风');
      await tester.tap(find.text('发送'));
      await tester.pumpAndSettle();
      expect(api.last, 'bullet/55/2/86000/晚风');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('弹幕设置'));
      await tester.pumpAndSettle();
      expect(find.text('恢复默认'), findsOneWidget);
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('全屏'));
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      verifyBottom();
      await tester.tap(find.byTooltip('评论区'));
      await tester.pumpAndSettle();
      expect(find.text('最新留言'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('退出全屏'));
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('只听音频'));
      await tester.pumpAndSettle();
      expect(result?.video.cid, 2);
      expect(result?.position.inMilliseconds, 86555);
      expect(result?.playing, play);
    });
  }

  testWidgets('Background play setting controls pause on app pause', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    var pauseCount = 0;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'resize') return call.arguments;
      if (call.method == 'create') {
        final id = call.arguments['id'];
        messenger.setMockMethodCallHandler(MethodChannel('bili/video/$id'), (
          cmd,
        ) async {
          if (cmd.method == 'pause') pauseCount++;
          return {
            'ms': 1000,
            'duration': 200000,
            'play': cmd.method != 'pause',
            'loading': false,
          };
        });
        return 0;
      }
      return null;
    });
    final player = _Player();
    final api = _Api();
    await tester.pumpWidget(
      MaterialApp(
        home: Watch(
          api: api,
          player: player,
          video: video,
          saved: (_) => false,
          add: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    settings.backgroundPlay = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(pauseCount, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    settings.backgroundPlay = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(pauseCount, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Texture video player renders Texture and hot-swaps textureId', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    var activeTexture = 101;
    var warmed = 0;
    var disposedId = -1;
    messenger.setMockMethodCallHandler(
      const MethodChannel('bili/video_texture'),
      (call) async {
        if (call.method == 'create') {
          messenger.setMockMethodCallHandler(
            const MethodChannel('bili/video/1001'),
            (cmd) async {
              if (cmd.method == 'warm') {
                warmed++;
                return null;
              }
              if (cmd.method == 'load' && warmed > 0) {
                activeTexture = 102;
              }
              return {
                'ms': 1000,
                'duration': 200000,
                'play': true,
                'loading': false,
                'textureId': activeTexture,
                'ratio': 16 / 9,
              };
            },
          );
          return {'id': 1001, 'textureId': 101, 'ratio': 16 / 9};
        }
        if (call.method == 'dispose') {
          disposedId = (call.arguments as num).toInt();
        }
        return null;
      },
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel('bili/video_texture'),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('bili/video/1001'),
        null,
      );
    });

    final player = _Player();
    final api = _PortraitApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Watch(
          api: api,
          player: player,
          video: video,
          feed: const [video, second],
          startPortrait: true,
          saved: (_) => false,
          add: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Texture), findsOneWidget);
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 101);
    expect(warmed, greaterThan(0));

    await tester.drag(
      find.byKey(const Key('video-gestures')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Texture>(find.byType(Texture)).textureId, 102);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(disposedId, 1001);
  });
}
