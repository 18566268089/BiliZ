import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/lyric_view.dart';
import 'package:bili_audio/player.dart';
import 'package:bili_audio/player_widgets.dart';
import 'package:bili_audio/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Player extends Fake implements BiliPlayer {
  @override
  List<Video> get tracks => [];
  @override
  final ValueNotifier<SleepTimerState> sleepTimer = ValueNotifier((
    active: false,
    afterTrack: false,
    remaining: Duration.zero,
  ));
}

void main() {
  setUp(
    () =>
        FlutterSecureStorage.setMockInitialValues({'bili_session': 'example'}),
  );
  testWidgets(
    'Groq key is opt-in, restored masked and removable independently',
    (tester) async {
      Future<void> open() async {
        await tester.pumpWidget(
          MaterialApp(
            home: ImportPage(
              true,
              '测试',
              () async => throw StateError('offline'),
              key: UniqueKey(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      const storage = FlutterSecureStorage();
      final box = find.byType(CheckboxListTile);
      final field = find.byType(TextField);
      await open();
      expect(tester.widget<CheckboxListTile>(box).value, false);
      await tester.enterText(field, 'example-key');
      await open();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      await tester.enterText(field, 'example-key');
      await tester.tap(box);
      await tester.pumpAndSettle();
      await open();
      expect(tester.widget<CheckboxListTile>(box).value, true);
      expect(tester.widget<TextField>(field).obscureText, true);
      expect(tester.widget<TextField>(field).controller!.text, 'example-key');
      await tester.enterText(field, 'updated-key');
      await tester.tap(find.text('开始扫描'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('同意并扫描'));
      await tester.pumpAndSettle();
      await open();
      expect(tester.widget<TextField>(field).controller!.text, 'updated-key');
      await tester.tap(box);
      await tester.pumpAndSettle();
      await open();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(await storage.readAll(), {'bili_session': 'example'});
    },
  );
  testWidgets('Both pages share the lyrics menu, import works without lyrics', (
    tester,
  ) async {
    final original = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = original);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayerPages(
            player: _Player(),
            item: const MediaItem(id: 'track', title: '城市晚风'),
            controls: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('导入歌词'), findsNothing);
    await tester.tap(find.byTooltip('歌词选项'));
    await tester.pumpAndSettle();
    expect(find.text('导入歌词'), findsOneWidget);
    expect(find.text('时间调整'), findsOneWidget);
    expect(find.text('编辑歌词'), findsOneWidget);
    await tester.tap(find.text('时间调整'));
    await tester.pumpAndSettle();
    expect(find.text('导入歌词'), findsOneWidget);
    await tester.tap(find.text('导入歌词'));
    await tester.pumpAndSettle();
    for (final text in ['扫描导入', '联网导入', '本地导入']) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('暂无歌词'), findsOneWidget);
    expect(find.text('编辑歌词'), findsNothing);
    await tester.tap(find.byTooltip('歌词选项'));
    await tester.pumpAndSettle();
    expect(find.text('编辑歌词'), findsOneWidget);
  });
  testWidgets(
    'Online fields share normal input settings, scan key stays private',
    (tester) async {
      for (final scan in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: ImportPage(
              scan,
              '城市晚风',
              () async => Uri(),
              key: ValueKey(scan),
            ),
          ),
        );
        final fields = tester
            .widgetList<EditableText>(find.byType(EditableText))
            .toList();
        expect(fields.length, scan ? 1 : 2);
        for (final field in fields) {
          expect(field.obscureText, scan);
          expect(field.autocorrect, !scan);
          expect(field.enableSuggestions, !scan);
          expect(field.keyboardType, TextInputType.text);
        }
      }
    },
  );
}
