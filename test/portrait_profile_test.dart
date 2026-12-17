import 'dart:math';
import 'dart:async';
import 'package:bili_audio/portrait_signals.dart';

import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/portrait_feed.dart';
import 'package:bili_audio/portrait_profile.dart';
import 'package:bili_audio/portrait_profile_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FirstDraw implements Random {
  _FirstDraw([this.ticket = 0]);
  final int ticket;
  @override
  int nextInt(int max) => ticket % max;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

class _FakeFeedApi extends BiliApi {
  final List<String> searched = [];
  final List<String> relatedSeeds = [];
  int rcmdCalls = 0;
  List<VideoCard> popular = [];
  Future<List<VideoCard>>? slow;
  @override
  Future<Feed> popularVideos(int page) async => (items: popular, popular: true);

  @override
  Future<SearchPage> search(
    String keyword,
    int page, {
    String order = 'totalrank',
  }) async {
    searched.add('$keyword#$page');
    return (
      items: [
        (
          video: Video(
            bvid: 'BV_KW_${keyword}_$page',
            title: '【$keyword】精选弹唱',
            owner: '音乐UP',
          ),
          views: 1000,
        ),
      ],
      more: true,
    );
  }

  @override
  Future<List<VideoCard>> related(String bvid) async {
    relatedSeeds.add(bvid);
    if (slow != null) return slow!;
    return [
      (
        video: const Video(bvid: 'BV_REL_1', title: '【吉他】指弹独奏', owner: '指弹大师'),
        views: 500,
      ),
    ];
  }

  @override
  Future<Feed> recommendations(int page) async {
    rcmdCalls++;
    return (
      items: [
        (
          video: Video(
            bvid: 'BV_RCMD_$page',
            title: '普通日常vlog$page',
            owner: '路人UP',
          ),
          views: 200,
        ),
      ],
      popular: false,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
  });

  test('extractProfileTerms parses brackets, Latin words and Chinese runs', () {
    final terms = extractProfileTerms('【翻唱】周杰伦 LoFi 吉他指弹 完整版');
    expect(terms, containsAll(['翻唱', 'lofi', '吉他', '指弹']));
    expect(terms, isNot(contains('完整版')));
  });

  test(
    'PortraitProfile learns from watch weights and persists interests',
    () async {
      final profile = PortraitProfile();
      expect(await profile.addInterest('吉他'), isNull);
      expect(await profile.addInterest('吉他'), isNotNull); // duplicate rejected

      // Quick skip gives negative weight.
      const skipped = Video(
        bvid: 'BV_SKIP',
        title: '【美食】探店vlog',
        owner: '美食UP',
        durationSeconds: 120,
      );
      await profile.recordWatch(skipped, watchedMs: 1500, durationMs: 120000);
      expect(profile.creatorWeights['美食UP']!, lessThan(0));
      expect(profile.seeds, isEmpty);

      // High completion gives positive weight and adds a seed.
      const loved = Video(
        bvid: 'BV_LOVE',
        title: '【翻唱】民谣吉他',
        owner: '音乐UP',
        durationSeconds: 100,
      );
      await profile.recordWatch(loved, watchedMs: 85000, durationMs: 100000);
      expect(profile.creatorWeights['音乐UP']!, greaterThan(1.5));
      expect(profile.seeds, contains('BV_LOVE'));

      // Score prefers matching interest + positive creator over skipped creator.
      final goodScore = profile.scoreCandidate(
        const Video(bvid: 'BV_NEW_1', title: '吉他独奏', owner: '音乐UP'),
      );
      final badScore = profile.scoreCandidate(
        const Video(bvid: 'BV_NEW_2', title: '【美食】探店', owner: '美食UP'),
      );
      expect(goodScore, greaterThan(badScore));

      // Persistence round-trip.
      final restored = PortraitProfile();
      await restored.load();
      expect(restored.interests, ['吉他']);
      expect(restored.seeds, contains('BV_LOVE'));
    },
  );

  test('PortraitFeed recalls by interest keywords and watch seeds', () async {
    final api = _FakeFeedApi();
    final profile = PortraitProfile();
    await profile.addInterest('吉他');
    await profile.recordAction(
      const Video(bvid: 'BV_SEED', title: '【吉他】晚风', owner: '音乐UP'),
      3.0,
    );
    // Test affinity once the seed's creator is outside the diversity window.
    for (var i = 0; i < 5; i++) {
      await profile.recordWatch(
        Video(bvid: 'other$i', title: 'other', owner: 'other$i'),
        watchedMs: 1000,
        durationMs: 100000,
      );
    }

    const start = Video(bvid: 'BV0', title: '起始视频', owner: '起始UP');
    final feed = PortraitFeed(
      api,
      const [start],
      0,
      start,
      profile: profile,
      random: _FirstDraw(),
    );

    final next = await feed.target(1);
    expect(api.searched, contains('吉他#1'));
    expect(api.relatedSeeds, contains('BV_SEED'));
    expect(api.relatedSeeds, contains(start.bvid));
    // Interest keyword match + creator affinity should rank highest.
    expect(next.bvid, 'BV_KW_吉他_1');
  });

  test('watch meter excludes seeking, paused time and repeated coverage', () {
    final meter = WatchMeter();
    meter.sample(45000, 0, active: true);
    meter.sample(45400, 400, active: true);
    meter.sample(99000, 800, active: true);
    meter.sample(99000, 1200, active: false);
    meter.sample(45000, 6500, active: true);
    meter.sample(45400, 6900, active: true);
    expect(meter.elapsed, 800);
    expect(meter.coverage, 400);
    meter.interrupt();
    meter.sample(10000, 7000, active: true);
    meter.sample(10800, 7400, active: true, fast: true);
    expect(meter.elapsed, 1200);
    expect(meter.coverage, 1200);
    expect(watchScore(1200, 1200, 100000), -3);
    expect(watchScore(15000, 15000, 90000), 1);
    expect(watchScore(15000, 15000, 30000), 2);
    expect(watchScore(27000, 27000, 30000), 4);
    expect(watchScore(27000, 27000, 30000, replay: true), 5);
  });

  test(
    'failed detail is excluded on retry and never becomes playback history',
    () async {
      final api = _FakeFeedApi();
      final profile = PortraitProfile();
      const start = Video(bvid: 'A', title: 'A');
      const home = Video(bvid: 'B', title: 'B');
      final feed = PortraitFeed(
        api,
        [home],
        0,
        start,
        profile: profile,
        random: _FirstDraw(),
      );
      final broken = await feed.target(1);
      expect(broken.bvid, 'BV_REL_1');
      feed.rejectUnavailable(broken);
      expect(await feed.target(1), home);
      expect(feed.videos, [start, home]);
      expect(profile.recent, isEmpty);
    },
  );

  test(
    'favorite entry prioritizes the originating collection and honors blocking',
    () async {
      final profile = PortraitProfile();
      const a = Video(bvid: 'A', title: '入口');
      const b = Video(bvid: 'B', title: '收藏内容', owner: '待屏蔽');
      final feed = PortraitFeed(
        _FakeFeedApi(),
        [a, b],
        0,
        a,
        profile: profile,
        random: _FirstDraw(),
        entry: FeedEntry.favorites,
      );
      expect((await feed.preview()).first, b);
      await profile.blockCreator(b.owner);
      expect((await feed.target(1)).bvid, isNot(b.bvid));
    },
  );

  test('mood weights follow consecutive engagement and skips', () {
    expect(FeedMood.from([1, -3, 2]).weights, [30, 20, 20, 15, 15]);
    expect(FeedMood.from([4, 1, -1]).weights, [20, 30, 35, 10, 5]);
    expect(FeedMood.from([-3, -1, -3]).weights, [25, 10, 5, 30, 30]);
  });

  test(
    'search entry recalls its query and previews without committing',
    () async {
      final api = _FakeFeedApi();
      final profile = PortraitProfile();
      const start = Video(bvid: 'start', title: '音乐');
      final feed = PortraitFeed(
        api,
        [],
        0,
        start,
        profile: profile,
        entry: FeedEntry.search,
        query: '民谣',
        random: _FirstDraw(),
      );
      final queue = await feed.preview();
      expect(api.searched, ['民谣#1']);
      expect(queue.first.bvid, 'BV_KW_民谣_1');
      expect(feed.videos, [start]);
      expect(profile.recent, isEmpty);
      expect((await feed.target(1)).bvid, queue.first.bvid);
    },
  );

  test(
    'exploration uses a separate popular source, skips change a preview',
    () async {
      const popular = Video(bvid: 'hot', title: '没见过的领域', owner: 'new');
      final api = _FakeFeedApi()..popular = [(video: popular, views: 0)];
      const start = Video(bvid: 'start', title: '音乐');
      const home = Video(bvid: 'home', title: '首页');
      final feed = PortraitFeed(
        api,
        [home],
        0,
        start,
        profile: PortraitProfile(),
        random: _FirstDraw(39),
      );
      expect((await feed.target(1)).bvid, 'hot');
      final change = PortraitFeed(
        api,
        [home],
        0,
        start,
        profile: PortraitProfile(),
        random: _FirstDraw(),
      );
      expect((await change.preview()).first.bvid, 'BV_REL_1');
      expect((await change.target(1, score: -3)).bvid, 'home');
    },
  );

  test(
    'slow related endpoint does not hold a ready homepage hostage',
    () async {
      final pending = Completer<List<VideoCard>>();
      final api = _FakeFeedApi()..slow = pending.future;
      const start = Video(bvid: 'start', title: 'start');
      const home = Video(bvid: 'home', title: '首页');
      final feed = PortraitFeed(
        api,
        [home],
        0,
        start,
        profile: PortraitProfile(),
      );
      expect(await feed.target(1).timeout(const Duration(seconds: 1)), home);
      pending.complete([]);
    },
  );

  test(
    'similar edits lose priority but versions with different lengths survive',
    () {
      const a = Video(bvid: 'A', title: '周杰伦《晴天》演唱会现场', durationSeconds: 200);
      const b = Video(
        bvid: 'B',
        title: '【4K】周杰伦晴天演唱会完整版',
        durationSeconds: 204,
      );
      expect(similarClip(a, b), isTrue);
      expect(
        similarClip(
          a,
          const Video(bvid: 'C', title: '周杰伦晴天演唱会', durationSeconds: 400),
        ),
        isFalse,
      );
    },
  );

  test(
    'cooldowns survive eviction from 500 recent BVs and clear with profile',
    () async {
      final profile = PortraitProfile();
      await profile.dislikeVideo(const Video(bvid: 'disliked', title: '不要'));
      await profile.recordWatch(
        const Video(bvid: 'done', title: '看完'),
        watchedMs: 9500,
        durationMs: 10000,
      );
      await profile.recordWatch(
        const Video(bvid: 'skip', title: '跳过'),
        watchedMs: 900,
        durationMs: 10000,
      );
      for (var i = 0; i < 500; i++) {
        await profile.recordWatch(
          Video(bvid: 'v$i', title: 'test'),
          watchedMs: 6000,
          durationMs: 100000,
        );
      }
      final restored = PortraitProfile();
      await restored.load();
      expect(restored.recent, hasLength(500));
      expect(restored.shortTerm, hasLength(20));
      expect(restored.recent, isNot(contains('skip')));
      for (final id in ['disliked', 'done', 'skip']) {
        expect(restored.cooling(id), isTrue);
      }
      await restored.clearLearned();
      expect(restored.shortTerm, isEmpty);
      expect(restored.cooling('disliked'), isFalse);
    },
  );

  test(
    'A → C, quick skip, reload and open B excludes C across sources',
    () async {
      final api = _FakeFeedApi();
      final profile = PortraitProfile();
      const a = Video(bvid: 'A', title: 'A');
      const b = Video(bvid: 'B', title: 'B');
      const c = Video(bvid: 'BV_REL_1', title: 'C', owner: '指弹大师');
      final first = PortraitFeed(api, [a, c], 0, a, profile: profile);
      final draws = await Future.wait([first.target(1), first.target(1)]);
      expect(draws.map((v) => v.bvid), [c.bvid, c.bvid]);
      expect(first.videos, hasLength(2));
      expect(profile.recent, isEmpty);
      first.index++;
      expect(await first.target(-1), a);
      await profile.recordWatch(c, watchedMs: 250, durationMs: 100000);
      final restored = PortraitProfile();
      await restored.load();
      final second = PortraitFeed(api, [b, c], 0, b, profile: restored);
      expect((await second.target(1)).bvid, 'BV_RCMD_1');
      expect(api.relatedSeeds, ['A', 'B']);
    },
  );

  test(
    'recent creator and blocked creator are avoided even on home input',
    () async {
      final profile = PortraitProfile();
      await profile.recordAction(
        const Video(bvid: 'old', title: 'x', owner: '指弹大师'),
        2,
        addSeed: false,
      );
      await profile.blockCreator('blocked');
      final restored = PortraitProfile();
      await restored.load();
      const start = Video(bvid: 'start', title: 'start');
      const fresh = Video(bvid: 'fresh', title: 'fresh', owner: 'new');
      final feed = PortraitFeed(
        _FakeFeedApi(),
        const [
          Video(bvid: 'blocked', title: 'x', owner: 'blocked'),
          Video(bvid: 'same', title: 'x', owner: '指弹大师'),
          fresh,
        ],
        0,
        start,
        profile: restored,
      );
      expect(await feed.target(1), fresh);
    },
  );

  test('repeated API pages never replay any of the 500 recent BVs', () async {
    final profile = PortraitProfile()
      ..decode('{"recent":["BV_REL_1","BV_RCMD_1","BV_RCMD_2","d","e"]}');
    const start = Video(bvid: 'start', title: 'start');
    final api = _FakeFeedApi();
    final feed = PortraitFeed(api, [], 0, start, profile: profile);
    await expectLater(feed.target(1), throwsA(isA<BiliException>()));
    expect(api.rcmdCalls, 2);
    profile.decode(
      '{"recent":["BV_REL_1","BV_RCMD_1","BV_RCMD_2","d","e","old"]}',
    );
    const old = Video(bvid: 'old', title: 'old');
    await expectLater(
      PortraitFeed(api, [old], 0, start, profile: profile).target(1),
      throwsA(isA<BiliException>()),
    );
  });

  testWidgets('PortraitProfileSheet adds, removes interests and clears learned', (
    tester,
  ) async {
    final profile = PortraitProfile();
    await profile.recordAction(
      const Video(bvid: 'BV1', title: '【翻唱】夜曲', owner: '海岸来信'),
      2.5,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showPortraitProfileSheet(ctx, profile: profile),
              child: const Text('打开画像'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开画像'));
    await tester.pumpAndSettle();
    expect(find.text('竖屏推荐画像'), findsOneWidget);
    expect(find.textContaining('海岸来信'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '科普');
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    expect(profile.interests, ['科普']);
    expect(find.text('科普'), findsOneWidget);

    await tester.tap(find.text('清空观看画像'));
    await tester.pumpAndSettle();
    expect(profile.topCreators(), isEmpty);
    // Manual interest keyword is preserved when clearing learned watch profile.
    expect(profile.interests, ['科普']);
  });

  test(
    'PortraitFeed keeps prefetched head stable across positive score changes',
    () async {
      final api = _FakeFeedApi();
      const start = Video(bvid: 'start', title: '音乐');
      const home = Video(bvid: 'home', title: '首页推荐');
      final feed = PortraitFeed(
        api,
        [home],
        0,
        start,
        profile: PortraitProfile(),
        random: _FirstDraw(),
      );
      final warmed = (await feed.preview(score: 0)).first;
      final swiped = await feed.target(1, score: 2.5);
      expect(swiped.bvid, warmed.bvid);
    },
  );
}
