import 'package:bili_audio/bili_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WBI signing matches an independently computed fixed vector', () {
    final result = signWbi(
      {'foo': '114', 'bar': '514', 'baz': 1919810},
      '7cd084941338484aae1ad9425b84077c4932caff0ff746eab6f01bf08b70ac45',
      timestamp: 1702204169,
    );
    expect(result['w_rid'], '6149fdadf571698ca7e6a567265cd0ee');
    expect(result['wts'], '1702204169');
  });
  test('Reserved punctuation is removed before encoding', () {
    final result = signWbi(
      {'title': "a!'()* b"},
      '0123456789abcdef' * 4,
      timestamp: 1,
    );
    expect(result['title'], 'a b');
  });
}
