import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'bili_api.dart';
import 'community_data.dart';

class Danmaku extends ChangeNotifier {
  Danmaku(this.api);
  final BiliApi api;
  bool enabled = false, closed = false;
  double opacity = .85, area = .5, size = 16, speed = 1;
  final types = {1, 4, 5};
  final words = <String>{};
  int aid = 0, cid = 0, segment = 0, revision = 0;
  final cache = <int, List<Bullet>>{};
  final loading = <int>{}, failed = <int>{};
  final sent = <Bullet>[];
  final prefs = SharedPreferencesAsync();
  static const key = 'danmaku.v1';
  static const length = 360000;
  void changed() {
    revision++;
    notifyListeners();
  }

  void reset() {
    types
      ..clear()
      ..addAll([1, 4, 5]);
    opacity = .85;
    area = .5;
    size = 16;
    speed = 1;
    changed();
  }

  Future<void> restore() async {
    final before = revision;
    try {
      final json = await prefs.getString(key);
      if (closed || json == null || before != revision) {
        return;
      }
      final data = jsonDecode(json);
      enabled = data['enabled'] == true;
      opacity = (data['opacity'] as num).toDouble().clamp(.15, 1);
      area = (data['area'] as num).toDouble().clamp(.25, 1);
      size = (data['size'] as num).toDouble().clamp(12, 24);
      speed = (data['speed'] as num).toDouble().clamp(.5, 2);
      types
        ..clear()
        ..addAll(List<int>.from(data['types']));
      words.addAll(List<String>.from(data['words']));
      changed();
    } catch (_) {
      /* Defaults remain available without storage. */
    }
  }

  Future<void> save() async {
    try {
      await prefs.setString(
        key,
        jsonEncode({
          'enabled': enabled,
          'opacity': opacity,
          'size': size,
          'speed': speed,
          'area': area,
          'types': types.toList(),
          'words': words.toList(),
        }),
      );
    } catch (_) {
      /* Session settings still apply. */
    }
  }

  void toggle() {
    enabled = !enabled;
    failed.clear();
    changed();
    save();
  }

  void sync(int video, int part, int ms, int duration) {
    if (cid != part) {
      cid = part;
      aid = video;
      cache.clear();
      failed.clear();
      loading.clear();
      sent.clear();
      revision++;
    }
    if (!enabled || aid == 0) {
      return;
    }
    final n = ms ~/ length + 1;
    if (segment != n) {
      segment = n;
      cache.removeWhere((k, _) => (k - n).abs() > 1);
      revision++;
    }
    fetch(n);
    if (n > 1 && ms % length < 20000) {
      fetch(n - 1);
    }
    if (ms % length > length - 20000 && duration > n * length) {
      fetch(n + 1);
    }
  }

  Future<void> fetch(int n) async {
    if (cache.containsKey(n) || failed.contains(n) || !loading.add(n)) {
      return;
    }
    final part = cid;
    try {
      final data = await api.bullets(aid, part, n);
      if (!closed && cid == part && (segment - n).abs() <= 1) {
        cache[n] = data;
      }
    } catch (_) {
      if (cid == part) {
        failed.add(n);
      }
    } finally {
      if (!closed && part == cid) {
        loading.remove(n);
        changed();
      }
    }
  }

  Iterable<Bullet> get visible => cache.values
      .expand((e) => e)
      .followedBy(sent)
      .where(
        (e) =>
            types.contains(e.mode <= 3 ? 1 : e.mode) &&
            !words.any(e.text.contains),
      );
  @override
  void dispose() {
    closed = true;
    super.dispose();
  }
}

class DanmakuSettings extends StatelessWidget {
  const DanmakuSettings(this.d, this.done, {super.key});
  final Danmaku d;
  final VoidCallback done;
  @override
  Widget build(BuildContext context) {
    Widget slider(
      String name,
      double value,
      double min,
      double max,
      int steps,
      String label,
      ValueChanged<double> set,
    ) => SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(name)),
          Expanded(
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: steps,
              onChanged: (v) {
                set(v);
                d.changed();
              },
              onChangeEnd: (_) => d.save(),
            ),
          ),
          SizedBox(
            width: 51,
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '弹幕设置',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    d.reset();
                    d.save();
                  },
                  child: const Text('恢复默认'),
                ),
                TextButton(onPressed: done, child: const Text('完成')),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                slider(
                  '不透明度',
                  d.opacity,
                  .15,
                  1,
                  17,
                  '${(100 * d.opacity).round()}%',
                  (v) => d.opacity = v,
                ),
                slider(
                  '显示区域',
                  d.area,
                  .25,
                  1,
                  3,
                  ['', '顶部¼', '上半屏', '顶部¾', '全屏'][(d.area * 4).round()],
                  (v) => d.area = v,
                ),
                slider(
                  '字号',
                  d.size,
                  12,
                  24,
                  6,
                  '${d.size.round()}',
                  (v) => d.size = v,
                ),
                slider(
                  '滚动速度',
                  d.speed,
                  .5,
                  2,
                  6,
                  '${d.speed}×',
                  (v) => d.speed = v,
                ),
                const Divider(),
                const Text(
                  '显示类型',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final e in {1: '滚动', 5: '顶部', 4: '底部'}.entries)
                      FilterChip(
                        label: Text(e.value),
                        selected: d.types.contains(e.key),
                        onSelected: (on) {
                          if (on) {
                            d.types.add(e.key);
                          } else {
                            d.types.remove(e.key);
                          }
                          d.changed();
                          d.save();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  '屏蔽关键词',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final word in d.words)
                      InputChip(
                        label: Text(word),
                        onDeleted: () {
                          d.words.remove(word);
                          d.changed();
                          d.save();
                        },
                      ),
                    ActionChip(
                      label: const Text('＋ 添加'),
                      onPressed: () async {
                        String value = '';
                        final result = await showDialog<String>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('添加屏蔽词'),
                            content: TextField(
                              autofocus: true,
                              maxLength: 30,
                              onChanged: (s) => value = s.trim(),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('取消'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, value),
                                child: const Text('添加'),
                              ),
                            ],
                          ),
                        );
                        if (result != null && result.isNotEmpty && !d.closed) {
                          d.words.add(result);
                          d.changed();
                          d.save();
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BulletLayer extends StatefulWidget {
  const BulletLayer(
    this.d,
    this.ms,
    this.running, {
    super.key,
    this.fast = false,
  });
  final Danmaku d;
  final int ms;
  final bool running, fast;
  @override
  State<BulletLayer> createState() => _Layer();
}

class _Layer extends State<BulletLayer> with SingleTickerProviderStateMixin {
  late final clock = AnimationController.unbounded(vsync: this);
  int revision = -1, window = -1;
  Size size = Size.zero;
  final lines = <_Line>[];
  @override
  void initState() {
    super.initState();
    tick();
  }

  @override
  void didUpdateWidget(BulletLayer old) {
    super.didUpdateWidget(old);
    if (widget.ms != old.ms ||
        widget.running != old.running ||
        widget.fast != old.fast) {
      tick();
    }
  }

  void tick() {
    clock.value = widget.ms.toDouble();
    if (widget.running) {
      clock.animateTo(
        widget.ms + (widget.fast ? 900.0 : 450.0),
        duration: const Duration(milliseconds: 450),
      );
    }
  }

  void clear() {
    for (final line in lines) {
      line.paint.dispose();
    }
    lines.clear();
  }

  @override
  void dispose() {
    clear();
    clock.dispose();
    super.dispose();
  }

  void arrange(Size bounds) {
    final d = widget.d;
    final w = widget.ms ~/ 10000;
    if (size == bounds && revision == d.revision && window == w) {
      return;
    }
    clear();
    revision = d.revision;
    size = bounds;
    window = w;
    final height = d.size * 1.45;
    final slots = List.filled(
      math.max(1, ((bounds.height * d.area - 8) / height).floor()),
      -1.0,
    );
    final clearAt = List.filled(slots.length, -1.0);
    final rate = (bounds.width + 130) / 6200 * d.speed;
    final items =
        d.visible
            .where(
              (b) => b.ms >= w * 10000 - 30000 && b.ms < (w + 1) * 10000 + 500,
            )
            .toList()
          ..sort((a, b) => a.ms.compareTo(b.ms));
    for (final b in items) {
      final fixed = b.mode >= 4;
      final available = fixed ? clearAt : slots;
      final lane = b.mode == 4
          ? available.lastIndexWhere((t) => t <= b.ms)
          : available.indexWhere((t) => t <= b.ms);
      if (lane < 0) {
        continue;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: b.text,
          style: TextStyle(
            color: Color(0xff000000 | b.color),
            fontSize: d.size,
            fontWeight: FontWeight.bold,
            height: 1.2,
            shadows: const [
              Shadow(blurRadius: 3, color: Colors.black),
              Shadow(offset: Offset(1, 1), color: Colors.black),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: fixed ? size.width - 12 : size.width * 1.5);
      final end = b.ms + (fixed ? 3800.0 : (size.width + tp.width) / rate);
      // Fixed text reserves the lane until it disappears. Rolling messages share velocity.
      slots[lane] = fixed ? end : b.ms + (tp.width + 20) / rate;
      clearAt[lane] = end;
      lines.add(
        _Line(tp, lane, 6 + lane * height, b.ms, end, fixed ? 0 : rate),
      );
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (_, box) {
        if (box.maxWidth < 20) {
          return const SizedBox.shrink();
        }
        arrange(box.biggest);
        return ClipRect(
          child: Opacity(
            opacity: widget.d.opacity,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _Painter(clock, lines, revision, window),
                size: box.biggest,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _Line {
  _Line(this.paint, this.lane, this.y, this.start, this.end, this.rate);
  final TextPainter paint;
  final int lane, start;
  final double y, end, rate;
}

class _Painter extends CustomPainter {
  _Painter(this.clock, this.lines, this.revision, this.window)
    : super(repaint: clock);
  final AnimationController clock;
  final List<_Line> lines;
  final int revision, window;
  @override
  void paint(Canvas canvas, Size size) {
    final ms = clock.value;
    for (final l in lines) {
      if (ms < l.start || ms >= l.end) {
        continue;
      }
      l.paint.paint(
        canvas,
        Offset(
          l.rate == 0
              ? (size.width - l.paint.width) / 2
              : size.width - (ms - l.start) * l.rate,
          l.y,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_Painter old) =>
      old.revision != revision || old.window != window;
}
