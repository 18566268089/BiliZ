import 'package:audio_service/audio_service.dart';
import 'package:bili_audio/player.dart';
import 'package:bili_audio/media_presentation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'private session omits original text and artwork but keeps playback identity',
    () {
      final item = MediaItem(
        id: 'BV1:1',
        title: '原曲',
        artist: '原作者',
        album: '原分组',
        displayTitle: '原曲',
        displaySubtitle: '原作者',
        duration: const Duration(seconds: 60),
        artUri: Uri.parse('https://example.org/private.jpg'),
      );
      final hidden = notificationItem(item, hidden: true);
      expect([hidden.title, hidden.displayTitle], ['音频播放中', '音频播放中']);
      expect([hidden.artist, hidden.displaySubtitle], ['善良的up主', '善良的up主']);
      expect([hidden.artUri, hidden.album, hidden.extras], [null, null, null]);
      expect(hidden.id, item.id);
      expect(hidden.duration, item.duration);
      expect(notificationItem(item, hidden: false), same(item));
    },
  );
  test('notification title stays on one line without losing part names', () {
    expect(mediaLine('  城市晚风\n  P2\t现场版 '), '城市晚风 P2 现场版');
    expect(mediaLine('   '), isEmpty);
  });

  test('duration updates preserve artwork headers only for the same cover', () {
    final item = MediaItem(
      id: '1',
      title: '城市晚风',
      artUri: mediaArtworkUri('//i0.hdslb.com/cover.jpg'),
      artHeaders: const {'Referer': 'https://www.bilibili.com/'},
    );
    final resolved = item.copyWith(duration: const Duration(seconds: 230));
    expect(resolved.artHeaders, item.artHeaders);
    expect(
      resolved
          .copyWith(artUri: Uri.parse('https://example.org/other'))
          .artHeaders,
      isNull,
    );
  });
}
