import 'dart:math' as math;
import 'models.dart';

/// Count only adjacent advancing samples. The position itself is for resume.
class WatchMeter {
  int elapsed = 0;
  int? _position, _time;
  bool replay = false;
  bool ended = false;
  final List<(int, int)> _ranges = [];
  int get coverage =>
      _ranges.fold(0, (total, span) => total + span.$2 - span.$1);

  void interrupt() {
    _position = _time = null;
  }

  void sample(
    int position,
    int now, {
    required bool active,
    bool fast = false,
    bool finished = false,
  }) {
    final prev = _position, at = _time;
    ended = finished;
    if ((active || finished) && prev != null && at != null) {
      final delta = position - prev;
      final wall = now - at;
      final speed = fast ? 2 : 1;
      if (wall > 0 &&
          wall <= 2000 &&
          delta > 0 &&
          delta <= wall * speed + 200) {
        elapsed += math.min(wall, (delta / speed).round());
        var start = prev, end = position;
        _ranges.removeWhere((span) {
          if (end < span.$1 || start > span.$2) return false;
          start = math.min(start, span.$1);
          end = math.max(end, span.$2);
          return true;
        });
        _ranges.add((start, end));
      }
    }
    _position = active ? position : null;
    _time = active ? now : null;
  }
}

double watchScore(int elapsed, int covered, int total, {bool replay = false}) {
  final ratio = total > 0 ? covered / total : 0.0;
  if (replay) return 5;
  if (ratio >= .90) return 4;
  if (ratio >= .50) return 2;
  if (elapsed >= 15000) return 1;
  if (elapsed < 2000) return -3;
  if (elapsed < 5000) return -1;
  return 0;
}

class RecentSignal {
  RecentSignal(this.video, this.weight);
  final Video video;
  final double weight;
  Map<String, dynamic> toJson() => {
    'id': video.bvid,
    'title': video.title,
    'owner': video.owner,
    'seconds': video.durationSeconds,
    'weight': weight,
  };
  static RecentSignal? parse(Object? data) {
    if (data is! Map ||
        data['id'] is! String ||
        data['title'] is! String ||
        data['owner'] is! String ||
        data['weight'] is! num ||
        data['seconds'] is! int) {
      return null;
    }
    return RecentSignal(
      Video(
        bvid: data['id'],
        title: data['title'],
        owner: data['owner'],
        durationSeconds: data['seconds'],
      ),
      (data['weight'] as num).toDouble(),
    );
  }
}

enum FeedMood {
  normal([30, 20, 20, 15, 15]),
  focused([20, 30, 35, 10, 5]),
  skipping([25, 10, 5, 30, 30]);

  const FeedMood(this.weights);
  // Long-term, short-term, current, homepage, exploration.
  final List<int> weights;
  static FeedMood from(Iterable<double> scores) {
    final last = scores.take(3).toList();
    if (last.length == 3 && last.every((s) => s < 0)) return skipping;
    if (last.length >= 2 && last.take(2).every((s) => s >= 1)) return focused;
    return normal;
  }
}
