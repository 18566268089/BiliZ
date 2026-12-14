import 'package:bili_audio/groq_check.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'GET models only, no redirect or audio, distinguish auth from connection',
    () async {
      final dio = Dio();
      addTearDown(dio.close);
      var code = 401;
      var body = '{"data":[]}';
      final requests = <RequestOptions>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request);
            handler.resolve(
              Response(requestOptions: request, statusCode: code, data: body),
            );
          },
        ),
      );
      Future<GroqStatus> probe(String key) =>
          checkGroq(dio, key, CancelToken());
      expect(await probe(' '), GroqStatus.reachable);
      final request = requests.single;
      expect(request.uri.toString(), 'https://api.groq.com/openai/v1/models');
      expect(request.method, 'GET');
      expect(request.data, isNull);
      expect(request.followRedirects, isFalse);
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(await probe(' example '), GroqStatus.invalid);
      expect(requests.last.headers['Authorization'], 'Bearer example');
      for (final pair in {
        200: GroqStatus.verified,
        302: GroqStatus.unexpected,
        403: GroqStatus.denied,
        429: GroqStatus.limited,
        503: GroqStatus.unavailable,
      }.entries) {
        code = pair.key;
        expect(await probe('example'), pair.value);
      }
      code = 200;
      body = '<html>login</html>';
      expect(await probe('example'), GroqStatus.unexpected);
    },
  );

  testWidgets(
    'Only manual checks, stale requests cancelled, timeout and retry',
    (tester) async {
      final dio = Dio();
      final input = TextEditingController();
      addTearDown(input.dispose);
      addTearDown(dio.close);
      final requests = <RequestInterceptorHandler>[];
      final options = <RequestOptions>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (req, handler) {
            options.add(req);
            requests.add(handler);
          },
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GroqCheckCard(dio: dio, input: input, enabled: true),
          ),
        ),
      );
      expect(requests, isEmpty);
      await tester.tap(find.text('检测连接'));
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('正在连接 Groq…'), findsOneWidget);
      expect(find.text('检测连接'), findsNothing);
      input.text = 'example';
      await tester.pump(const Duration(milliseconds: 20));
      expect(options.single.cancelToken!.isCancelled, true);
      requests.single.resolve(
        Response(requestOptions: options.single, statusCode: 401),
      );
      await tester.pumpAndSettle();
      expect(find.text('检测连接'), findsOneWidget);
      await tester.tap(find.text('检测连接'));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.text('连接超时'), findsOneWidget);
      expect(options.last.cancelToken!.isCancelled, true);
      await tester.tap(find.text('重试'));
      await tester.pump(const Duration(milliseconds: 20));
      requests.last.resolve(
        Response(
          requestOptions: options.last,
          statusCode: 200,
          data: '{"data":[]}',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Groq 连接正常'), findsOneWidget);
      input.clear();
      await tester.pumpAndSettle();
      expect(find.text('检测连接'), findsOneWidget);
      expect(requests.length, 3);
    },
  );
}
