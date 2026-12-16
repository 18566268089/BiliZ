import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

const _stopWords = {
  '的',
  '了',
  '和',
  '是',
  '在',
  '有',
  '我',
  '你',
  '他',
  '她',
  '它',
  '这',
  '那',
  '一个',
  '这个',
  '那个',
  '什么',
  '怎么',
  '为什么',
  '视频',
  '合集',
  '完整版',
  '官方',
  '现场',
  '纯享',
  '高清',
  '最新',
  '推荐',
  '日常',
  '分享',
  '来了',
  '真的',
  '太好',
  '居然',
  '竟然',
  '原来',
  '如何',
  '关于',
  '一起',
  '可以',
  '没有',
  '不是',
  '就是',
  '还是',
  '但是',
  '因为',
  '所以',
  '如果',
  '已经',
  '开始',
  '之后',
  '时候',
  '今天',
  '大家',
  '自己',
  '我们',
  '你们',
  '他们',
  'bilibili',
  'b站',
  'bv',
  'pv',
  'mv',
  'av',
  'hd',
  '4k',
  '1080p',
};

/// Extracts meaningful Chinese phrases and Latin tokens from a video title.
List<String> extractProfileTerms(String title) {
  final terms = <String>{};
  final cleaned = title.trim();
  if (cleaned.isEmpty) return const [];

  void addTerm(String raw) {
    final t = raw.trim().toLowerCase();
    if (t.length < 2 || t.length > 16) return;
    if (_stopWords.contains(t)) return;
    if (RegExp(r'^\d+$').hasMatch(t)) return;
    terms.add(t);
  }

  // Bracketed tags like 【翻唱】 or 《原神》 are usually strong topic labels.
  for (final m in RegExp(r'[【\[《「『(（]([^】\]》」』)）]{2,12})[】\]》」』)）]')
      .allMatches(cleaned)) {
    final inner = m.group(1)!.trim();
    for (final piece in inner.split(RegExp(r'[\s/·•,，、|｜+]+'))) {
      addTerm(piece);
    }
  }

  // Latin / numeric words (e.g. Vocaloid, ASMR, Python, LoFi).
  for (final m in RegExp(r'[A-Za-z][A-Za-z0-9_+#-]{1,15}').allMatches(cleaned)) {
    addTerm(m.group(0)!);
  }

  // Chinese runs: keep short chunks (2-4 chars) intact, or sample 2-char phrases
  // from longer chunks so similar titles share terms without a heavy segmenter.
  for (final m in RegExp(r'[\u4e00-\u9fff]{2,}').allMatches(cleaned)) {
    final run = m.group(0)!;
    if (run.length <= 4) {
      addTerm(run);
      if (run.length == 4) {
        addTerm(run.substring(0, 2));
        addTerm(run.substring(2, 4));
      }
    } else {
      addTerm(run.substring(0, 2));
      addTerm(run.substring(run.length - 2));
      for (int i = 0; i + 2 <= run.length && terms.length < 10; i += 2) {
        addTerm(run.substring(i, i + 2));
      }
    }
    if (terms.length >= 10) break;
  }

  return terms.take(10).toList();
}

/// Local user interest profile for portrait recommendations.
class PortraitProfile extends ChangeNotifier {
  static const storageKey = 'portrait.profile.v1';
  static const maxInterests = 20;
  static const maxTags = 60;
  static const maxCreators = 40;
  static const maxSeeds = 12;
  static const maxRecent = 150;

  final SharedPreferencesAsync prefs = SharedPreferencesAsync();
  final List<String> _interests = [];
  final Map<String, double> _tagWeights = {};
  final Map<String, double> _creatorWeights = {};
  final List<String> _seeds = [];
  final List<String> _recent = [];
  int revision = 0;

  List<String> get interests => List.unmodifiable(_interests);
  Map<String, double> get tagWeights => Map.unmodifiable(_tagWeights);
  Map<String, double> get creatorWeights => Map.unmodifiable(_creatorWeights);
  List<String> get seeds => List.unmodifiable(_seeds);
  List<String> get recent => List.unmodifiable(_recent);

  bool get hasSignals =>
      _interests.isNotEmpty ||
      _seeds.isNotEmpty ||
      _tagWeights.isNotEmpty ||
      _creatorWeights.isNotEmpty;

  List<MapEntry<String, double>> topTags({int limit = 12}) {
    final entries =
        _tagWeights.entries.where((e) => e.value > 0.15).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(limit).toList();
  }

  List<MapEntry<String, double>> topCreators({int limit = 8}) {
    final entries =
        _creatorWeights.entries.where((e) => e.value > 0.15).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(limit).toList();
  }

  Future<void> load() async {
    try {
      final raw = await prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      decode(raw);
    } catch (_) {
      /* Keep empty defaults if storage is unavailable or corrupted. */
    }
  }

  void decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map) return;
    _interests
      ..clear()
      ..addAll(
        (data['interests'] as List? ?? [])
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(maxInterests),
      );
    _tagWeights.clear();
    final tags = data['tags'];
    if (tags is Map) {
      for (final entry in tags.entries) {
        if (entry.key is String && entry.value is num) {
          _tagWeights[entry.key as String] = (entry.value as num).toDouble();
        }
      }
    }
    _creatorWeights.clear();
    final creators = data['creators'];
    if (creators is Map) {
      for (final entry in creators.entries) {
        if (entry.key is String && entry.value is num) {
          _creatorWeights[entry.key as String] =
              (entry.value as num).toDouble();
        }
      }
    }
    _seeds
      ..clear()
      ..addAll(
        (data['seeds'] as List? ?? []).whereType<String>().take(maxSeeds),
      );
    _recent
      ..clear()
      ..addAll(
        (data['recent'] as List? ?? []).whereType<String>().take(maxRecent),
      );
    notifyListeners();
  }

  String encode() => jsonEncode({
    'interests': _interests,
    'tags': _tagWeights,
    'creators': _creatorWeights,
    'seeds': _seeds,
    'recent': _recent,
  });

  Future<void> save() async {
    try {
      await prefs.setString(storageKey, encode());
    } catch (_) {
      /* Storage failures should never interrupt playback. */
    }
  }

  /// Adds a user-specified interest keyword. Returns an error message or null.
  Future<String?> addInterest(String raw) async {
    final keyword = raw.trim();
    if (keyword.isEmpty) return '请输入兴趣关键词';
    if (keyword.runes.length > 20) return '关键词不能超过 20 个字';
    if (_interests.any((e) => e.toLowerCase() == keyword.toLowerCase())) {
      return '该兴趣关键词已存在';
    }
    if (_interests.length >= maxInterests) {
      return '最多添加 $maxInterests 个兴趣关键词';
    }
    _interests.insert(0, keyword);
    revision++;
    notifyListeners();
    await save();
    return null;
  }

  Future<void> removeInterest(String keyword) async {
    if (!_interests.remove(keyword)) return;
    revision++;
    notifyListeners();
    await save();
  }

  /// Records watch duration & completion ratio to update the local profile.
  Future<void> recordWatch(
    Video video, {
    required int watchedMs,
    required int durationMs,
  }) async {
    if (video.bvid.isEmpty) return;
    _rememberRecent(video.bvid);
    final watchedSec = math.max(0, watchedMs) / 1000.0;
    final totalSec = durationMs > 0
        ? durationMs / 1000.0
        : math.max(0, video.durationSeconds).toDouble();
    final ratio = totalSec > 0 ? (watchedSec / totalSec).clamp(0.0, 1.0) : 0.0;

    final double weight;
    if (watchedSec < 3.0 && ratio < 0.1) {
      // Quick skip: gentle negative signal.
      weight = -1.2;
    } else if (watchedSec < 10.0 && ratio < 0.25) {
      weight = 0.2;
    } else {
      weight = (0.5 + ratio * 2.0 + math.min(watchedSec / 60.0, 1.5))
          .clamp(0.5, 4.0);
    }

    _applySignal(
      video,
      weight,
      addSeed: watchedSec >= 20.0 || ratio >= 0.45,
    );
    await save();
  }

  /// Records an explicit positive interaction (favorite, save, listen, author).
  Future<void> recordAction(
    Video video,
    double weight, {
    bool addSeed = true,
  }) async {
    if (video.bvid.isEmpty) return;
    _rememberRecent(video.bvid);
    _applySignal(video, weight, addSeed: addSeed);
    await save();
  }

  void _rememberRecent(String bvid) {
    _recent.remove(bvid);
    _recent.insert(0, bvid);
    if (_recent.length > maxRecent) {
      _recent.removeRange(maxRecent, _recent.length);
    }
  }

  void _applySignal(Video video, double weight, {required bool addSeed}) {
    _decay(_tagWeights, 0.985);
    _decay(_creatorWeights, 0.985);

    if (video.owner.isNotEmpty) {
      _creatorWeights[video.owner] =
          ((_creatorWeights[video.owner] ?? 0) + weight).clamp(-8.0, 25.0);
    }
    for (final term in extractProfileTerms(video.title)) {
      _tagWeights[term] = ((_tagWeights[term] ?? 0) + weight * 0.7)
          .clamp(-8.0, 25.0);
    }
    if (addSeed && weight > 0) {
      _seeds.remove(video.bvid);
      _seeds.insert(0, video.bvid);
      if (_seeds.length > maxSeeds) {
        _seeds.removeRange(maxSeeds, _seeds.length);
      }
    }
    _prune(_tagWeights, maxTags);
    _prune(_creatorWeights, maxCreators);
    notifyListeners();
  }

  void _decay(Map<String, double> map, double factor) {
    map.updateAll((_, v) => v * factor);
    map.removeWhere((_, v) => v.abs() < 0.05);
  }

  void _prune(Map<String, double> map, int limit) {
    if (map.length <= limit) return;
    final keys = map.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    map
      ..clear()
      ..addEntries(keys.take(limit));
  }

  /// Clears learned watch history & weights while keeping manual interests.
  Future<void> clearLearned() async {
    _tagWeights.clear();
    _creatorWeights.clear();
    _seeds.clear();
    _recent.clear();
    revision++;
    notifyListeners();
    await save();
  }

  /// Resets all profile state including manual interests (used by tests).
  void resetForTest() {
    _interests.clear();
    _tagWeights.clear();
    _creatorWeights.clear();
    _seeds.clear();
    _recent.clear();
    revision = 0;
  }

  /// Scores a candidate video according to interests, learned weights, and
  /// diversity / freshness constraints.
  double scoreCandidate(
    Video video, {
    String? lastOwner,
    Set<String>? recentSet,
  }) {
    double score = 0;
    final lowerTitle = video.title.toLowerCase();
    final lowerOwner = video.owner.toLowerCase();

    // User-added interest keywords have the strongest positive pull.
    for (final keyword in _interests) {
      final k = keyword.toLowerCase();
      if (lowerTitle.contains(k) || lowerOwner.contains(k)) {
        score += 5.0;
      }
    }

    // Learned tag weights.
    for (final term in extractProfileTerms(video.title)) {
      final w = _tagWeights[term];
      if (w != null) score += w;
    }

    // Learned creator affinity.
    if (video.owner.isNotEmpty) {
      final cw = _creatorWeights[video.owner];
      if (cw != null) score += cw * 1.4;
    }

    // Diversity: avoid back-to-back videos from the same creator.
    if (lastOwner != null &&
        lastOwner.isNotEmpty &&
        video.owner == lastOwner) {
      score -= 3.0;
    }

    // Freshness: penalize recently watched videos.
    final seen = recentSet ?? _recent.toSet();
    if (seen.contains(video.bvid)) {
      score -= 6.0;
    }

    return score;
  }
}

final portraitProfile = PortraitProfile();
