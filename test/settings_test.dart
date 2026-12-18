import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/app_settings.dart';
import 'package:bili_audio/media_status.dart';
import 'package:bili_audio/player.dart';
import 'package:bili_audio/playlist_library.dart';
import 'package:bili_audio/settings_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Player extends BaseAudioHandler implements BiliPlayer {
  @override
  String get engineStatus => 'ready';
  @override
  String? get lastServiceError => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  test('通知诊断按实际发布的卡片显示样式', () {
    expect(mediaLayoutLabel({'cards': 0}), '尚未发布');
    expect(mediaLayoutLabel({'customCard': true}), '樱花白 V4');
    expect(
      mediaLayoutLabel({
        'systemCover': true,
        'hasCover': true,
        'customCard': true,
      }),
      '樱花白 V4 · 系统封面',
    );
    expect(
      mediaLayoutLabel({'systemCover': true, 'hasCover': false}),
      contains('未检测到大图'),
    );
    expect(
      mediaLayoutLabel({
        'singleCover': true,
        'hasCover': true,
        'twilight': true,
      }),
      '系统单封面',
    );
    expect(
      mediaLayoutLabel({'singleCover': true, 'hasCover': false}),
      contains('未检测到大图'),
    );
  });
  setUpAll(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets(
    'smart privacy persists group choices independently of global mode',
    (tester) async {
      addTearDown(() {
        settings.privacy = NotificationPrivacy.off;
        settings.privateQueues.clear();
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: PrivacyPage(
            groups: [
              PlaylistGroup('group-1', '通勤'),
              PlaylistGroup('group-2', '学习'),
            ],
          ),
        ),
      );
      await tester.tap(find.text('智能隐私模式'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('通勤'));
      await tester.tap(find.text('通勤'));
      await tester.pumpAndSettle();
      final saved = AppSettings();
      await saved.load();
      expect(saved.hidesQueue('group-1'), isTrue);
      expect(saved.hidesQueue('group-2'), isFalse);
      expect(saved.hidesQueue(allAudioId), isFalse);
      saved.privacy = NotificationPrivacy.always;
      expect(saved.hidesQueue(offlineQueueId), isTrue);
      saved.privacy = NotificationPrivacy.off;
      expect(saved.hidesQueue('group-1'), isFalse);
      saved.privacy = NotificationPrivacy.smart;
      expect(saved.hidesQueue('group-1'), isTrue);
    },
  );
  test('10 distinct palettes in both modes', () {
    expect(themes.map((e) => e.name).toSet().length, 10);
    for (final dark in [true, false]) {
      final schemes = themes.map((e) => e.build(dark).colorScheme);
      expect(schemes.map((e) => e.primary).toSet().length, 10);
      for (final scheme in schemes) {
        expect(scheme.brightness, dark ? Brightness.dark : Brightness.light);
        expect(
          (scheme.primary.computeLuminance() -
                  scheme.onPrimary.computeLuminance())
              .abs(),
          greaterThan(.22),
        );
      }
    }
  });
  test('Preference persistence and deletion of resume checkpoint', () async {
    final config = AppSettings()
      ..remember = false
      ..unplug = false
      ..autoplay = true
      ..backgroundPlay = true
      ..lyricSize = 3
      ..palette = 9
      ..mode = ThemeMode.dark;
    await config.prefs.setStringList('resume.v1', ['id', '700']);
    await config.save();
    final loaded = AppSettings();
    await loaded.load();
    expect(
      [
        loaded.remember,
        loaded.unplug,
        loaded.autoplay,
        loaded.backgroundPlay,
        loaded.lyricSize,
        loaded.palette,
        loaded.mode,
      ],
      [false, false, true, true, 3, 9, ThemeMode.dark],
    );
    expect(await loaded.prefs.getStringList('resume.v1'), isNull);
  });
  test(
    'Media hints distinguish channel, playback, missing session and posting failure',
    () {
      final data = <String, dynamic>{
        'service': true,
        'active': true,
        'nativePlaying': true,
        'cards': 1,
        'token': true,
        'state': 3,
        'metadata': true,
      };
      expect(diagnoseMedia(data, false), contains('先播放'));
      expect(diagnoseMedia(data, true), contains('已收到'));
      expect(diagnoseMedia({...data, 'channel': 0}, true), contains('渠道已关闭'));
      expect(diagnoseMedia({...data, 'token': false}, true), contains('缺少'));
      expect(diagnoseMedia({...data, 'cards': 0}, true), contains('没有返回'));
      expect(
        diagnoseMedia({...data, 'publishError': 'SecurityException'}, true),
        contains('拒绝'),
      );
    },
  );
  testWidgets('Preview before apply, switches and bottom diagnostics', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var retry = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('bili/media_status'),
      (call) async {
        if (call.method == 'retry') {
          retry = true;
          return true;
        }
        return {'device': 'sample', 'service': true, 'cards': 0};
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: themes.first.build(false),
        home: SettingsPage(
          player: _Player(),
          account: '测试',
          loggedIn: true,
          onAccount: () {},
        ),
      ),
    );
    await tester.tap(find.text('主题与配色'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('海盐蓝'));
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(settings.palette, 0);
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(settings.palette, 1);
    expect(settings.mode, ThemeMode.dark);
    await tester.tap(find.text('耳机断开时暂停'));
    await tester.pumpAndSettle();
    expect(settings.unplug, false);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('通知栏播放器诊断'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('刷新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重新发布'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(retry, true);
    expect(find.text('复制结果'), findsOneWidget);
  });
}
