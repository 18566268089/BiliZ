import 'dart:convert';
import 'dart:typed_data';

int number(dynamic v) => int.tryParse('$v') ?? 0;

typedef ReplyPicture = ({String url, int width, int height});

List<ReplyPicture> parsePictures(dynamic rows) {
  if (rows is! List) return const [];
  final pictures = <ReplyPicture>[];
  for (final row in rows.whereType<Map>()) {
    final src = row['img_src'];
    if (src is! String) continue;
    final raw = src.trim();
    final uri = Uri.tryParse(raw.startsWith('//') ? 'https:$raw' : raw);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        !uri.host.endsWith('.hdslb.com') &&
            !uri.host.endsWith('.biliimg.com') ||
        uri.userInfo.isNotEmpty ||
        uri.path.isEmpty) {
      continue;
    }
    pictures.add((
      url: uri.replace(scheme: 'https').toString(),
      width: number(row['img_width']),
      height: number(row['img_height']),
    ));
  }
  return pictures;
}

class Reply {
  final int id, mid, count, time;
  final String user, face, message;
  int likes;
  bool liked;
  final List<Reply> children;
  final List<ReplyPicture> pictures;
  String get preview =>
      pictures.isEmpty ? message : '${message.trim()} [图片]'.trim();
  Reply(Map m)
    : id = number(m['rpid']),
      mid = number(m['mid']),
      user = m['member']?['uname'] ?? '用户',
      face = m['member']?['avatar'] ?? '',
      message = m['content']?['message'] ?? '',
      pictures = parsePictures(m['content']?['pictures']),
      time = number(m['ctime']),
      likes = number(m['like']),
      liked = m['action'] == 1,
      count = number(m['rcount']),
      children = parseReplies(m['replies']);
}

List<Reply> parseReplies(dynamic rows) => [
  for (final row in (rows as List? ?? []).whereType<Map>())
    if (number(row['rpid']) > 0) Reply(row),
];
typedef ReplyPage = ({List<Reply> rows, String? next});
ReplyPage parseReplyPage(Map data, String offset, bool thread) {
  final rows = parseReplies(data['replies']);
  if (thread) {
    final page = data['page'] ?? {};
    final n = int.tryParse(offset) ?? 1;
    return (
      rows: rows,
      next: rows.isNotEmpty && n * number(page['size']) < number(page['count'])
          ? '${n + 1}'
          : null,
    );
  }
  final cursor = data['cursor'] ?? {};
  final next = cursor['pagination_reply']?['next_offset']?.toString();
  return (
    rows: rows,
    next:
        cursor['is_end'] == true ||
            next == null ||
            next.isEmpty ||
            next == offset
        ? null
        : next,
  );
}

class Bullet {
  final int ms, mode, color;
  final String text;
  const Bullet(this.ms, this.text, {this.mode = 1, this.color = 0xffffff});
}

// Read only the display fields of DmSegMobileReply and skip unknown wire fields.
class _Wire {
  final Uint8List bytes;
  int i = 0;
  _Wire(this.bytes);
  int varint() {
    int value = 0;
    for (int shift = 0; shift < 70 && i < bytes.length; shift += 7) {
      final b = bytes[i++];
      value |= (b & 127) << shift;
      if (b < 128) {
        return value;
      }
    }
    throw const FormatException('弹幕数据异常');
  }

  Uint8List block() {
    final length = varint();
    if (length < 0 || length > bytes.length - i) {
      throw const FormatException('弹幕长度异常');
    }
    final start = i;
    i += length;
    return Uint8List.sublistView(bytes, start, i);
  }

  void skip(int tag) {
    switch (tag & 7) {
      case 0:
        varint();
        break;
      case 1:
        i += 8;
        break;
      case 2:
        block();
        break;
      case 5:
        i += 4;
        break;
      default:
        throw const FormatException('弹幕格式异常');
    }
    if (i > bytes.length) {
      throw const FormatException('弹幕内容不完整');
    }
  }

  bool get more => i < bytes.length;
}

List<Bullet> decodeBullets(List<int> bytes) {
  final wire = _Wire(bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
  final list = <Bullet>[];
  while (wire.more) {
    final tag = wire.varint();
    if (tag != 10) {
      wire.skip(tag);
      continue;
    }
    final e = _Wire(wire.block());
    int time = 0, mode = 1, color = 0xffffff;
    String text = '';
    while (e.more) {
      final key = e.varint();
      switch (key) {
        case 16:
          time = e.varint();
          break;
        case 24:
          mode = e.varint();
          break;
        case 40:
          color = e.varint();
          break;
        case 58:
          text = utf8
              .decode(e.block(), allowMalformed: true)
              .replaceAll(RegExp(r'[\r\n]+'), ' ')
              .trim();
          break;
        default:
          e.skip(key);
      }
    }
    if (text.isNotEmpty &&
        text.length <= 300 &&
        mode >= 1 &&
        mode <= 5 &&
        time >= 0) {
      list.add(Bullet(time, text, mode: mode, color: color));
    }
  }
  return list..sort((a, b) => a.ms.compareTo(b.ms));
}
