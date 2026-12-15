import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/media_presentation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('notification title stays on one line without losing part names', () {
    expect(mediaLine('  城市晚风\n  P2\t现场版 '), '城市晚风 P2 现场版');
    expect(mediaLine('   '), isEmpty);
  });

  test('duration updates preserve artwork headers only for the same cover', () {
    final item = MediaItem(
      id: '1', title: '城市晚风',
      artUri: mediaArtworkUri('//i0.hdslb.com/cover.jpg'),
      artHeaders: const {'Referer': 'https://www.bilibili.com/'},
    );
    final resolved = item.copyWith(duration: const Duration(seconds: 230));
    expect(resolved.artHeaders, item.artHeaders);
    expect(resolved.copyWith(artUri: Uri.parse('https://example.org/other')).artHeaders, isNull);
  });
}
