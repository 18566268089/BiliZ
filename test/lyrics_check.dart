import 'dart:io';
import 'package:bili_audio/lyrics.dart';

void check(bool ok) {
  if (!ok) throw StateError('lyric check failed');
}

void main() {
  final l = Lyrics.parse(
    '\uFEFF[ti:test]\n[offset:100]\n[00:01.2][00:05.50]第一行\n[00:02.100]第二行',
  );
  check(
    l.lines.length == 3 &&
        l.active(1099) == -1 &&
        l.active(1100) == 0 &&
        l.active(2000) == 1 &&
        l.active(5400) == 2,
  );
  check(l.shift(500).active(1699) == -1 && l.shift(500).active(1700) == 0);
  final s = Lyrics.parse(
    '1\r\n00:00:01,250 --> 00:00:03,020\r\n一\r\n二\r\n\r\n2\r\n00:00:05,000 --> 00:00:07,000\r\n三',
  );
  check(
    s.active(1250) == 0 &&
        s.active(3020) == -1 &&
        s.active(5000) == 1 &&
        s.lines.first.text == '一\n二',
  );
  final v = Lyrics.parse(
    'WEBVTT\n\n01:05.012 --> 01:06.500 align:start\n<b>字幕</b>',
  );
  check(v.active(65012) == 0 && v.lines.first.text == '字幕');
  final t = Lyrics.parse('甲\n乙');
  check(!t.timed && t.lines.length == 2);
  check(Lyrics.decode(l.encode()).encode() == l.encode());
  check(parseStamp(stamp(7891234)) == 7891234);
  check(
    Lyrics.segments([
          {'start': 1.234, 'end': 2.5, 'text': '词'},
        ]).active(1234) ==
        0,
  );
  stdout.writeln('PASS LRC SRT VTT TXT offset persistence ASR');
}
