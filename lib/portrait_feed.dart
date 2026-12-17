import 'dart:async';
import 'dart:math';

import 'bili_api.dart';
import 'models.dart';
import 'portrait_profile.dart';
import 'portrait_signals.dart';

enum FeedEntry { home, tab, search, favorites, history }

class PortraitFeed {
  PortraitFeed(
    this.api,
    List<Video> initial,
    this.page,
    Video current, {
    PortraitProfile? profile,
    Random? random,
    this.entry = FeedEntry.home,
    this.query = '',
  }) : profile = profile ?? portraitProfile,
       _random = random ?? Random(),
       videos = [current] {
    _revision = this.profile.revision;
    _add(
      entry == FeedEntry.favorites || entry == FeedEntry.tab
          ? _personal
          : _home,
      initial,
      30,
    );
  }

  bool get _tabOnly => entry == FeedEntry.tab && query.isNotEmpty;

  final BiliApi api;
  final PortraitProfile profile;
  final FeedEntry entry;
  final String query;
  final Random _random;
  final List<Video> videos;
  final List<Video> _home = [], _personal = [], _popular = [], _related = [];
  final Map<String, int> _pages = {};
  final Set<String> _usedSeeds = {};
  final Set<String> _unavailable = {};
  int page;
  int index = 0;
  late int _revision;
  int _cursor = 0, _popularPage = 0, _epoch = 0;
  int? _origin;
  Future<void>? _loading;
  Future<Video>? _pending;
  List<Video> _queue = [];
  double? _previewScore;
  Object? _failure;

  void _add(List<Video> pool, Iterable<Video> batch, int limit) {
    final ids = {
      ...videos.map((v) => v.bvid),
      ...profile.recent,
      ...pool.map((v) => v.bvid),
      ..._unavailable,
    };
    for (final v in batch) {
      if (pool.length >= limit) break;
      if (v.bvid.isNotEmpty &&
          !profile.isBlockedCreator(v.owner) &&
          !profile.cooling(v.bvid) &&
          ids.add(v.bvid)) {
        pool.add(v);
      }
    }
  }

  void _sync() {
    if (_revision != profile.revision) {
      _revision = profile.revision;
      _cursor = 0;
      _usedSeeds.clear();
      _pages.clear();
      _personal.clear();
      videos.removeRange(index + 1, videos.length);
      _origin = null;
    }
    if (_origin == index) return;
    _origin = index;
    _epoch++;
    _failure = null;
    _related.clear();
    _queue = [];
    _pending = null;
    _loading = null;
    final used = {...profile.recent, ...videos.map((v) => v.bvid)};
    for (final pool in [_home, _personal, _popular]) {
      pool.removeWhere(
        (v) =>
            used.contains(v.bvid) ||
            profile.cooling(v.bvid) ||
            profile.isBlockedCreator(v.owner),
      );
    }
  }

  Future<void> _fill(int epoch) async {
    final current = videos[index];
    final ready = Completer<void>();
    bool getReady() => _tabOnly
        ? _personal.isNotEmpty
        : [_personal, _home, _related, _popular].any((p) => p.isNotEmpty);
    Future<void> collect(
      List<Video> pool,
      int max,
      Future<List<VideoCard>> Function() fetch,
    ) async {
      try {
        final cards = await fetch().timeout(const Duration(seconds: 4));
        if (_epoch != epoch || _revision != profile.revision) return;
        _add(pool, cards.map((e) => e.video), max);
        if (getReady() && !ready.isCompleted) ready.complete();
      } catch (e) {
        if (epoch == _epoch) _failure = e;
      }
    }

    if (_tabOnly) {
      if (_personal.length < 6) {
        final next = (_pages[query] ?? page) + 1;
        await collect(_personal, 30, () async {
          final result = await api.search(
            query,
            next,
            order: next % 3 == 0 ? 'pubdate' : 'totalrank',
          );
          if (_epoch == epoch) _pages[query] = next;
          return result.items;
        });
      }
      return;
    }

    Future<void> home() => collect(_home, 30, () async {
      final result = await api.recommendations(page + 1);
      if (_epoch == epoch) page++;
      return result.items;
    });
    final requests = <Future<void>>[
      if (current.bvid.isNotEmpty && !profile.isBlockedCreator(current.owner))
        collect(_related, 20, () => api.related(current.bvid)),
      if (_home.isEmpty || (_home.length < 6 && index > 0)) home(),
      if (_popular.length < 4)
        collect(_popular, 20, () async {
          final result = await api.popularVideos(_popularPage + 1);
          if (_epoch == epoch) _popularPage++;
          return result.items;
        }),
    ];
    if (_personal.length < 6) {
      final interests = [
        if (query.isNotEmpty && index < 5) query,
        ...profile.interests,
      ];
      if (interests.isNotEmpty) {
        final keyword = interests[_cursor++ % interests.length];
        final next = (_pages[keyword] ?? 0) + 1;
        requests.add(
          collect(_personal, 30, () async {
            final result = await api.search(
              keyword,
              next,
              order: next % 3 == 0 ? 'pubdate' : 'totalrank',
            );
            if (_epoch == epoch) _pages[keyword] = next;
            return result.items;
          }),
        );
      }
      for (final seed in profile.seeds) {
        if (seed == current.bvid || !_usedSeeds.add(seed)) continue;
        requests.add(collect(_personal, 30, () => api.related(seed)));
        break;
      }
    }
    // Keep late results in their pools, but do not let a slow source block swiping.
    final done = Future.wait(requests).then<void>((_) {});
    if (!getReady()) await Future.any([done, ready.future]);
    if (_epoch != epoch) return;
    if (getReady()) {
      await done.timeout(const Duration(milliseconds: 120), onTimeout: () {});
    } else {
      await home();
    }
  }

  // Preview never commits a BV to playback history.
  Future<List<Video>> preview({double? score}) async {
    _sync();
    if (index + 1 < videos.length) return [videos[index + 1]];
    final epoch = _epoch;
    await (_loading ??= _fill(epoch));
    if (_epoch != epoch || _revision != profile.revision || _origin != index) {
      return [];
    }
    final negativeShift =
        score != null &&
        score < 0 &&
        (_previewScore == null || _previewScore! >= 0);
    if (_queue.isEmpty ||
        negativeShift ||
        _queue.any(
          (v) =>
              profile.recent.contains(v.bvid) ||
              profile.cooling(v.bvid) ||
              profile.isBlockedCreator(v.owner),
        )) {
      _previewScore = score;
      _queue = _rank(score);
    }
    if (_queue.isEmpty) {
      _loading = null;
      throw _failure ?? const BiliException('暂无新推荐，请稍后再试');
    }
    return List.unmodifiable(_queue);
  }

  // A previously selected item with unavailable details must not trap the next swipe.
  void rejectUnavailable(Video video) {
    if (index + 1 != videos.length - 1 || videos.last.bvid != video.bvid) {
      return;
    }
    _unavailable.add(video.bvid);
    videos.removeLast();
    for (final pool in [_personal, _home, _related, _popular]) {
      pool.removeWhere((v) => v.bvid == video.bvid);
    }
    _queue = [];
    _loading = null;
  }

  Future<Video> target(int delta, {double? score}) async {
    final next = index + delta;
    if (next < 0) throw const BiliException('已经是第一条推荐');
    if (delta <= 0) return videos[next];
    _sync();
    if (next < videos.length) return videos[next];
    final request = _pending ??= preview(score: score).then((queue) {
      if (queue.isEmpty || _revision != profile.revision || index + 1 != next) {
        throw const BiliException('推荐已更新，请重新滑动');
      }
      videos.add(queue.first);
      return queue.first;
    });
    try {
      return await request;
    } finally {
      if (identical(request, _pending)) _pending = null;
    }
  }

  List<Video> _rank(double? score) {
    final current = videos[index];
    final signals = profile.shortTerm
        .where((e) => e.video.bvid != current.bvid)
        .toList();
    final mood = FeedMood.from([?score, ...signals.map((s) => s.weight)]);
    final recent = profile.recent.toSet();
    final used = {...recent, ...videos.map((v) => v.bvid)};
    final candidates = {
      for (final v in _tabOnly
          ? _personal
          : [..._home, ..._related, ..._personal, ..._popular])
        if (!used.contains(v.bvid) &&
            !profile.cooling(v.bvid) &&
            !profile.isBlockedCreator(v.owner))
          v.bvid: v,
    };
    if (candidates.isEmpty) return [];
    final owners = [
      current.owner,
      ...profile.recentOwners,
    ].where((s) => s.isNotEmpty).take(5).toSet();
    final prior = [current, ...signals.take(9).map((s) => s.video)];
    final priorTerms = prior
        .map((v) => extractProfileTerms(v.title).toSet())
        .toList();
    final recentTopics = priorTerms.length < 3
        ? <String>{}
        : priorTerms.take(3).reduce((a, b) => a.intersection(b));
    final entryTerms = extractProfileTerms(videos.first.title).toSet();
    final affinities = <String, double>{};
    for (var i = 0; i < signals.length; i++) {
      for (final term in extractProfileTerms(signals[i].video.title)) {
        affinities[term] =
            (affinities[term] ?? 0) + signals[i].weight * (1 - i / 20);
      }
    }
    final ranked = <String, double>{}, hot = <String, double>{};
    final repetitive = <String>{};
    final known = profile.creatorWeights;
    for (final v in candidates.values) {
      final terms = extractProfileTerms(v.title).toSet();
      final overlap = terms.intersection(priorTerms.first).length;
      final short =
          terms.fold<double>(0, (sum, t) => sum + (affinities[t] ?? 0)) +
          overlap * (score ?? 1);
      hot[v.bvid] = short;
      var value =
          profile.scoreCandidate(
            v,
            lastOwner: current.owner,
            recentSet: recent,
          ) +
          short.clamp(-10, 10);
      if (index < 5) {
        value +=
            terms.intersection(entryTerms).length *
            (entry == FeedEntry.history ? 3 : 1);
        if (query.isNotEmpty &&
            v.title.toLowerCase().contains(query.toLowerCase())) {
          value += 8;
        }
        if (entry == FeedEntry.favorites && _personal.contains(v)) value += 4;
      }
      if (terms.intersection(recentTopics).isNotEmpty ||
          prior.any((old) => similarClip(old, v))) {
        repetitive.add(v.bvid);
      }
      ranked[v.bvid] = value;
    }
    var eligible = candidates.values.toList();
    void prefer(bool Function(Video) test) {
      final subset = eligible.where(test).toList();
      if (subset.isNotEmpty) eligible = subset;
    }

    prefer((v) => !repetitive.contains(v.bvid));
    prefer((v) => !owners.contains(v.owner));
    if (score != null && score < 0) {
      final relatedIds = _related.map((v) => v.bvid).toSet();
      prefer((v) => !relatedIds.contains(v.bvid) && (hot[v.bvid] ?? 0) >= 0);
    }
    final ids = eligible.map((v) => v.bvid).toSet();
    List<Video> pool(List<Video> values) =>
        values.where((v) => ids.contains(v.bvid)).toList();
    final explore = pool(_popular);
    if (explore.isEmpty) {
      explore.addAll(eligible.where((v) => !known.containsKey(v.owner)));
    }
    if (explore.isEmpty) explore.addAll(eligible);
    final pools = [
      pool(_personal),
      eligible.where((v) => hot[v.bvid]! > 0).toList(),
      pool(_related),
      pool(_home),
      explore,
    ];
    final weights = [...mood.weights];
    if (index < 3 && mood != FeedMood.skipping) {
      if (entry == FeedEntry.search || entry == FeedEntry.favorites) {
        weights[0] += 40;
      }
      if (entry == FeedEntry.history) weights[2] += 30;
    }
    final active = [
      for (int i = 0; i < pools.length; i++)
        if (pools[i].isNotEmpty) i,
    ];
    var ticket = _random.nextInt(active.fold<int>(0, (n, i) => n + weights[i]));
    final source = active.firstWhere((i) => (ticket -= weights[i]) < 0);
    final selected = pools[source]..shuffle(_random);
    int compare(Video a, Video b) => ranked[b.bvid]!.compareTo(ranked[a.bvid]!);
    if (source != 4) {
      selected.sort(compare);
      final count = min(10, selected.length);
      var rank = _random.nextInt(count * (count + 1) ~/ 2);
      for (var i = 0; i < count; i++) {
        rank -= count - i;
        if (rank < 0) {
          selected.insert(0, selected.removeAt(i));
          break;
        }
      }
    }
    final first = selected.first;
    eligible.removeWhere((v) => v.bvid == first.bvid);
    eligible.sort(compare);
    return [first, ...eligible.take(4)];
  }
}

bool similarClip(Video a, Video b) {
  String clean(String s) => s.toLowerCase().replaceAll(
    RegExp(r'高清|完整版|纯享|现场版?|4k|1080p|[^a-z0-9\u4e00-\u9fff]'),
    '',
  );
  final x = clean(a.title), y = clean(b.title);
  if (x.length < 4 || y.length < 4) return false;
  if (a.durationSeconds > 0 &&
      b.durationSeconds > 0 &&
      (a.durationSeconds - b.durationSeconds).abs() >
          max(10, a.durationSeconds * .15)) {
    return false;
  }
  if (x == y) return true;
  Set<String> grams(String s) => {
    for (int i = 1; i < s.length; i++) s.substring(i - 1, i + 1),
  };
  final left = grams(x), right = grams(y);
  return left.intersection(right).length >=
      (a.owner.isNotEmpty && a.owner == b.owner ? .7 : .85) *
          min(left.length, right.length);
}

// Keep the current BV anchored while looking up its neighbours in publication order.
class AuthorFeed {
  AuthorFeed(this.api, this.entry, this.info, this.ms, this.playing);
  final BiliApi api;
  final Video entry;
  final WatchInfo info;
  final int ms;
  final bool playing;
  Creator? profile;
  int index = 0, firstPage = 1, lastPage = 1, total = 0;
  List<Video> videos = [];
  bool detached = false;
  int get ordinal => (firstPage - 1) * 30 + index + 1;
  Future<void> locate() async {
    var current = await api.works(info.author, 1);
    total = current.total;
    final first = current;
    int page = 1, low = 2, high = (total + 29) ~/ 30;
    while (true) {
      final found = current.videos.indexWhere((v) => v.bvid == entry.bvid);
      if (found >= 0) {
        index = found;
        firstPage = lastPage = page;
        videos = List.of(current.videos);
        videos[index] = entry;
        return;
      }
      if (low > high || current.dates.isEmpty || info.published == 0) {
        break;
      }
      if (info.published <= current.dates.last) {
        low = page + 1;
      } else if (info.published >= current.dates.first) {
        high = page - 1;
      } else {
        break;
      }
      if (low > high) {
        break;
      }
      page = (low + high) ~/ 2;
      current = await api.works(info.author, page);
    }
    // Collaborations and unlisted videos may not be present on the space page.
    detached = true;
    videos = [entry, ...first.videos];
  }

  Future<Video> target(int delta) async {
    if (videos.isEmpty) {
      await locate();
    }
    if (index + delta < 0 && firstPage > 1) {
      final batch = await api.works(info.author, firstPage - 1);
      if (batch.videos.isNotEmpty) {
        firstPage--;
        videos.insertAll(0, batch.videos);
        index += batch.videos.length;
      }
    }
    if (index + delta >= videos.length && lastPage * 30 < total) {
      final batch = await api.works(info.author, lastPage + 1);
      if (batch.videos.isNotEmpty) {
        lastPage++;
        videos.addAll(batch.videos);
      }
    }
    if (index + delta < 0) {
      throw const BiliException('已经是第一条作品');
    }
    if (index + delta >= videos.length) {
      throw const BiliException('没有更多公开作品');
    }
    return videos[index + delta];
  }
}
