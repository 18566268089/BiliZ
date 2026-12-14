import 'dart:convert';

String stamp(int ms) {
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(ms ~/ 60000)}:${pad(ms ~/ 1000 % 60)}.${(ms % 1000).toString().padLeft(3, "0")}';
}

int? parseStamp(String input) {
  final m = RegExp(
    r'^(?:(\d+):)?(\d+):([0-5]?\d)(?:[.,](\d{1,3}))?$',
  ).firstMatch(input.trim());
  if (m == null) return null;
  final minutes = int.tryParse(m[2]!);
  final hours = int.tryParse(m[1] ?? '0');
  if (minutes == null ||
      hours == null ||
      minutes > 999999 ||
      hours > 9999 ||
      (m[1] != null && minutes > 59)) {
    return null;
  }
  return ((hours * 60 + minutes) * 60 + int.parse(m[3]!)) * 1000 +
      int.parse((m[4] ?? '').padRight(3, '0'));
}

class Cue {
  const Cue(this.text, [this.start, this.end]);
  final String text;
  final int? start, end;
  List<Object?> toJson() => [text, start, end];
}

class Lyrics {
  Lyrics(this.lines, [this.offset = 0]);
  final List<Cue> lines;
  final int offset;
  bool get timed => lines.any((c) => c.start != null);
  Lyrics shift(int value) => Lyrics(lines, value);
  String encode() => jsonEncode([offset, lines]);
  factory Lyrics.decode(String raw) {
    final data = jsonDecode(raw) as List;
    return Lyrics([for (final c in data[1]) Cue(c[0], c[1], c[2])], data[0]);
  }
  int active(int ms) {
    final t = ms - offset;
    int best = -1;
    for (int i = 0; i < lines.length; i++) {
      final c = lines[i];
      if (c.start != null &&
          c.start! <= t &&
          (c.end == null || c.end! > t) &&
          (best < 0 || lines[best].start! <= c.start!)) {
        best = i;
      }
    }
    return best;
  }

  factory Lyrics.segments(List segments) {
    final list = <Cue>[];
    for (final s in segments) {
      final text = (s['text'] as String).trim();
      final a = ((s['start'] as num) * 1000).round(),
          b = ((s['end'] as num) * 1000).round();
      if (text.isNotEmpty && a >= 0 && b > a) list.add(Cue(text, a, b));
    }
    if (list.isEmpty) throw const FormatException('未识别出带时间轴的人声');
    return Lyrics(list);
  }
  factory Lyrics.parse(String raw) {
    final source = raw
        .replaceFirst('\uFEFF', '')
        .replaceAll(RegExp(r'\r\n?'), '\n')
        .trim();
    if (source.isEmpty || source.contains('\x00')) {
      throw const FormatException('文件为空或编码不支持');
    }
    final cues = <Cue>[];
    int offset = 0;
    if (source.contains('-->') || source.startsWith('WEBVTT')) {
      for (final block in source.split(RegExp(r'\n[ \t]*\n+'))) {
        final rows = block.split('\n');
        final i = rows.indexWhere((r) => r.contains('-->'));
        if (i < 0) continue;
        final pair = rows[i].split('-->');
        final start = parseStamp(pair.first),
            end = parseStamp(pair.last.trim().split(RegExp(r'\s+')).first);
        final text = rows
            .skip(i + 1)
            .join('\n')
            .replaceAll(RegExp('<[^>]*>'), '')
            .trim();
        if (start != null && end != null && end > start && text.isNotEmpty) {
          cues.add(Cue(text, start, end));
        }
      }
    } else {
      final tag = RegExp(r'\[(\d+:\d{1,2}(?:[.:,]\d{1,3})?)\]');
      final plain = <Cue>[];
      for (final line in source.split('\n')) {
        final meta = RegExp(
          r'^\[offset:\s*([+-]?\d+)\]',
          caseSensitive: false,
        ).firstMatch(line);
        if (meta != null) {
          offset = -(int.tryParse(meta[1]!) ?? 0);
          continue;
        }
        if (RegExp(
          r'^\[(ar|ti|al|by|length|re|ve):',
          caseSensitive: false,
        ).hasMatch(line)) {
          continue;
        }
        final text = line.replaceAll(tag, '').trim();
        if (text.isEmpty) continue;
        final tags = tag.allMatches(line);
        if (tags.isEmpty) plain.add(Cue(text));
        for (final m in tags) {
          final t = parseStamp(
            m[1]!.replaceFirstMapped(RegExp(r'^(\d+:\d+):'), (v) => '${v[1]}.'),
          );
          if (t != null) cues.add(Cue(text, t));
        }
      }
      if (cues.isEmpty) cues.addAll(plain);
    }
    if (cues.isEmpty) throw const FormatException('没有找到有效字幕');
    if (cues.first.start != null) {
      cues.sort((a, b) => a.start!.compareTo(b.start!));
    }
    return Lyrics(cues, offset);
  }
}
