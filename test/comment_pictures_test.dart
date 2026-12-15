import 'package:bili_audio/community_data.dart';
import 'package:bili_audio/comment_pictures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final reply = Reply({
    'rpid': 88,
    'content': {
      'message': '',
      'pictures': [
        {
          'img_src': '//i0.hdslb.com/a.jpg',
          'img_width': 800,
          'img_height': 600,
        },
        {'img_src': 'http://i1.hdslb.com/b.jpg'},
        {'img_src': 'https://i1.hdslb.com.example.org/b.jpg'},
        null,
      ],
    },
    'replies': [
      {
        'rpid': 89,
        'content': {
          'message': '回复',
          'pictures': [
            {'img_src': 'https://i2.hdslb.com/c.png'},
          ],
        },
      },
    ],
  });
  test('picture-only replies, nested images and invalid entries', () {
    expect(reply.preview, '[图片]');
    expect(reply.pictures.length, 2);
    expect(reply.pictures.first.url, 'https://i0.hdslb.com/a.jpg');
    expect(reply.pictures.last.url, 'https://i1.hdslb.com/b.jpg');
    expect(reply.children.single.preview, '回复 [图片]');
    expect(
      Reply({
        'content': {'message': '文字'},
      }).preview,
      '文字',
    );
  });
  testWidgets('open second picture, swipe, zoom and close', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CommentPictures(reply.pictures))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('查看评论图片 2'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(680, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
    for (int i = 0; i < 2; i++) {
      await tester.tapAt(const Offset(200, 180));
      await tester.pump(const Duration(milliseconds: 70));
    }
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
          .transformationController!
          .value
          .getMaxScaleOnAxis(),
      2,
    );
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsNothing);
  });
}
