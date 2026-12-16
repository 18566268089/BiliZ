import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/portrait_feed.dart';
import 'package:bili_audio/portrait_profile.dart';
import 'package:bili_audio/portrait_profile_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeFeedApi extends BiliApi {
  final List<String> searched = [];
  final List<String> relatedSeeds = [];
  int rcmdCalls = 0;

  @override
  Future<SearchPage> search(String keyword, int page) async {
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
    return [
      (
        video: const Video(
          bvid: 'BV_REL_1',
          title: '【吉他】指弹独奏',
          owner: '指弹大师',
        ),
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

  test('PortraitProfile learns from watch weights and persists interests', () async {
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
  });

  test('PortraitFeed recalls by interest keywords and watch seeds', () async {
    final api = _FakeFeedApi();
    final profile = PortraitProfile();
    await profile.addInterest('吉他');
    await profile.recordAction(
      const Video(bvid: 'BV_SEED', title: '【吉他】晚风', owner: '音乐UP'),
      3.0,
    );

    const start = Video(bvid: 'BV0', title: '起始视频', owner: '起始UP');
    final feed = PortraitFeed(api, const [start], 0, start, profile: profile);

    final next = await feed.target(1);
    expect(api.searched, contains('吉他#1'));
    expect(api.relatedSeeds, contains('BV_SEED'));
    // Interest keyword match + creator affinity should rank highest.
    expect(next.bvid, 'BV_KW_吉他_1');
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
}
