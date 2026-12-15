import 'dart:convert';
import 'dart:typed_data';

import 'package:bili_audio/bili_api.dart';
import 'package:bili_audio/models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _Transport implements HttpClientAdapter {
  static const raw =
      '7cd084941338484aae1ad9425b84077c4932caff0ff746eab6f01bf08b70ac45';
  int code = 0, status = 200, posts = 0;
  late RequestOptions post;
  late Map<String, String> form;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final nav = options.uri.path == '/x/web-interface/nav';
    if (!nav) {
      posts++;
      post = options;
      form = Uri.splitQueryString(
        await utf8.decoder.bind(requestStream!).join(),
      );
    }
    return ResponseBody.fromString(
      jsonEncode(
        nav
            ? {
                'code': 0,
                'data': {
                  'mid': 42,
                  'uname': 'test',
                  'isLogin': true,
                  'wbi_img': {
                    'img_url':
                        'https://example.org/${raw.substring(0, 32)}.png',
                    'sub_url': 'https://example.org/${raw.substring(32)}.png',
                  },
                },
              }
            : {
                'code': code,
                'message': '请求失败',
                'data': {'dmid': 1},
              },
      ),
      nav ? 200 : status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Transport http;
  late BiliApi api;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({
      'bili_session': 'SESSDATA=test; bili_jct=sample',
    });
    http = _Transport();
    api = BiliApi(adapter: http);
    await api.restore();
  });

  test(
    'signed danmaku keeps the text in the form and sends aid and part cid',
    () async {
      const text = '好听! (live) + & 🎵';
      await api.sendBullet(55, 213, 86000, text);
      expect(http.posts, 1);
      expect(http.post.method, 'POST');
      expect(http.post.uri.path, '/x/v2/dm/post');
      final query = http.post.uri.queryParameters;
      expect(
        query,
        signWbi(
          {'web_location': 1315873, 'csrf': 'sample'},
          _Transport.raw,
          timestamp: int.parse(query['wts']!),
        ),
      );
      expect(http.form['msg'], text);
      expect(http.form['aid'], '55');
      expect(http.form.containsKey('pid'), isFalse);
      expect(http.form['oid'], '213');
      expect(http.form['progress'], '86000');
      expect(http.form['csrf'], 'sample');
    },
  );

  for (final entry in {-111: '重新登录', 36703: '发送过快', 36711: '禁止发送弹幕'}.entries) {
    test('specific failure for ${entry.key} without duplicate posts', () async {
      http.code = entry.key;
      await expectLater(
        api.sendBullet(55, 213, 0, 'hello'),
        throwsA(
          isA<BiliException>().having(
            (e) => e.message,
            'message',
            contains(entry.value),
          ),
        ),
      );
      expect(http.posts, 1);
    });
  }
  test('HTTP rejection never echoes session tokens', () async {
    http.status = 412;
    await expectLater(
      api.sendBullet(55, 213, 0, 'hello'),
      throwsA(
        isA<BiliException>().having(
          (e) => e.message,
          'message',
          allOf(contains('412'), isNot(contains('sample'))),
        ),
      ),
    );
    expect(http.posts, 1);
  });
}
