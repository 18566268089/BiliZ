import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/download_manager.dart';
import 'package:bili_audio/models.dart';
import 'package:bili_audio/player.dart';
import 'package:bili_audio/video_progress.dart';
import 'package:bili_audio/watch.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const video = Video(bvid: 'BV1', cid: 2, title: 'Test', durationSeconds: 100);

class OfflineApi extends BiliApi {
  @override
  Future<Uri> audio(Video video, {bool forScan = false}) async =>
      Uri.parse('https://example.invalid/audio');
  @override
  Future<WatchInfo> detail(Video video) async =>
      throw const BiliException('offline');
  @override
  Future<StreamPair> streams(Video video, {int qn = 64}) =>
      throw StateError('unexpected online stream');
}

class Player extends BaseAudioHandler implements BiliPlayer {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const dirChannel = MethodChannel('bili/downloads');
  late Directory root;
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    root = Directory.systemTemp.createTempSync('biliz-test-');
    messenger.setMockMethodCallHandler(dirChannel, (_) async => root.path);
    downloadManager.resetForTest();
    videoProgress.resetForTest();
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(dirChannel, null);
    root.deleteSync(recursive: true);
  });
  DownloadEntry completed(int quality) {
    final id = 'BV1_2_v$quality';
    final dir = Directory('${root.path}/$id')..createSync();
    String file(String name) =>
        (File('${dir.path}/$name.m4s')..writeAsStringSync(name)).path;
    return DownloadEntry(
      id: id,
      video: video,
      audioOnly: false,
      quality: quality,
      status: DownloadStatus.completed,
      createdAt: 0,
      videoPath: file('video'),
      audioPath: file('audio'),
    );
  }

  Future<void> restore(List<DownloadEntry> entries) async {
    await downloadManager.prefs.setString(
      DownloadManager.storageKey,
      jsonEncode(entries),
    );
    await downloadManager.ensureLoaded();
  }

  test(
    'cold-start deletion and clear remove actual task directories',
    () async {
      final a = completed(64), b = completed(80);
      await restore([a, b]);
      await downloadManager.remove(a.id);
      expect(File(a.videoPath!).existsSync(), false);
      expect(File(b.videoPath!).existsSync(), true);
      downloadManager.resetForTest();
      await downloadManager.ensureLoaded();
      await downloadManager.clearAll();
      expect(root.listSync(), isEmpty);
    },
  );
  test(
    'legacy progress survives switching and completing another part',
    () async {
      await videoProgress.prefs.setString(
        VideoProgressStore.storageKey,
        '{"BV1":{"cid":1,"ms":20000}}',
      );
      await videoProgress.save('BV1', cid: 2, ms: 30000, durationMs: 100000);
      videoProgress.resetForTest();
      expect((await videoProgress.read('BV1'))?.cid, 2);
      expect((await videoProgress.read('BV1', cid: 1))?.ms, 20000);
      await videoProgress.save('BV1', cid: 2, ms: 99000, durationMs: 100000);
      expect(await videoProgress.read('BV1', cid: 2), isNull);
      expect((await videoProgress.read('BV1'))?.cid, 1);
    },
  );
  testWidgets(
    'offline playback loads selected quality and position despite detail failure',
    (tester) async {
      final a = completed(64), b = completed(80);
      await restore([a, b]);
      await videoProgress.save('BV1', cid: 2, ms: 33000, durationMs: 100000);
      const texture = MethodChannel('bili/video_texture');
      const surface = MethodChannel('bili/video/123');
      Map? loaded;
      messenger.setMockMethodCallHandler(
        texture,
        (call) async =>
            call.method == 'create' ? {'id': 123, 'textureId': 99} : null,
      );
      messenger.setMockMethodCallHandler(surface, (call) async {
        if (call.method == 'load') loaded = call.arguments as Map;
        return {
          'ms': 33000,
          'duration': 100000,
          'play': true,
          'loading': false,
        };
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(texture, null);
        messenger.setMockMethodCallHandler(surface, null);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Watch(
            api: OfflineApi(),
            player: Player(),
            video: video,
            downloadId: b.id,
            saved: (_) => false,
            add: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(loaded?['video'], Uri.file(b.videoPath!).toString());
      expect(loaded?['audio'], Uri.file(b.audioPath!).toString());
      expect(loaded?['ms'], 33000);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final scenario in [
    'resume',
    'wrong range',
    'ignored range',
    '416 correct',
    '416 stale',
    'short body',
  ]) {
    test('download $scenario', () async {
      final dir = Directory('${root.path}/BV1_2_a')..createSync();
      final target = File('${dir.path}/audio.m4a');
      File('${target.path}.part').writeAsStringSync('ab');
      final requests = <String?>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (req, handler) {
            requests.add(req.headers['Range'] as String?);
            final (status, range, data, length) = requests.length > 1
                ? (200, '', 'abcd', 4)
                : switch (scenario) {
                    'resume' => (206, 'bytes 2-3/4', 'cd', 2),
                    'wrong range' => (206, 'bytes 1-3/4', 'bcd', 3),
                    '416 correct' => (416, 'bytes */2', '', 0),
                    '416 stale' => (416, 'bytes */4', '', 0),
                    'short body' => (200, '', 'abc', 4),
                    _ => (200, '', 'abcd', 4),
                  };
            handler.resolve(
              Response<ResponseBody>(
                requestOptions: req,
                statusCode: status,
                headers: Headers.fromMap({
                  'content-length': ['$length'],
                  'content-range': [range],
                }),
                data: ResponseBody.fromString(data, status),
              ),
            );
          },
        ),
      );
      final manager = DownloadManager(client: dio);
      final done = Completer<void>();
      manager.addListener(() {
        if (manager.runningCount == 0 &&
            manager.entries.single.status != DownloadStatus.queued &&
            !done.isCompleted) {
          done.complete();
        }
      });
      final item = await manager.enqueue(OfflineApi(), video, audioOnly: true);
      await done.future.timeout(const Duration(seconds: 5));
      expect(requests, [
        'bytes=2-',
        if (scenario == 'wrong range' || scenario == '416 stale') null,
      ]);
      if (scenario == 'short body') {
        expect(item.status, DownloadStatus.failed);
        expect(target.existsSync(), false);
      } else {
        expect(item.status, DownloadStatus.completed, reason: item.error);
        expect(
          target.readAsStringSync(),
          scenario == '416 correct' ? 'ab' : 'abcd',
        );
      }
    });
  }
}
