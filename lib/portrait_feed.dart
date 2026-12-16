import 'bili_api.dart';
import 'models.dart';
import 'portrait_profile.dart';

class PortraitFeed {
  PortraitFeed(
    this.api,
    List<Video> initial,
    this.page,
    Video current, {
    PortraitProfile? profile,
  }) : profile = profile ?? portraitProfile,
       videos = [] {
    _profileRevision = this.profile.revision;
    final list = List.of(initial);
    final found = list.indexWhere((v) => v.bvid == current.bvid);
    if (!this.profile.hasSignals) {
      videos.addAll(list);
      if (found < 0) {
        videos.insert(0, current);
        index = 0;
      } else {
        index = found;
      }
    } else {
      videos.add(current);
      index = 0;
      for (final v in list) {
        if (v.bvid != current.bvid && _seenPool.add(v.bvid)) {
          _pool.add(v);
        }
      }
    }
  }

  final BiliApi api;
  final PortraitProfile profile;
  final List<Video> videos;
  final List<Video> _pool = [];
  final Set<String> _seenPool = {};
  final Map<String, int> _interestPages = {};
  final Set<String> _usedSeeds = {};
  int page;
  late int index;
  int _profileRevision = 0;
  int _interestCursor = 0;
  bool _recalledForRevision = false;

  void _syncRevision() {
    if (_profileRevision == profile.revision) return;
    _profileRevision = profile.revision;
    _interestCursor = 0;
    _interestPages.clear();
    _usedSeeds.clear();
    _recalledForRevision = false;
    // Drop unviewed future videos so updated interests take effect immediately.
    if (index + 1 < videos.length) {
      videos.removeRange(index + 1, videos.length);
    }
    _pool.clear();
    _seenPool.clear();
  }

  Future<void> _refill(Set<String> existing) async {
    Object? lastError;
    int added = 0;

    void enqueue(Iterable<Video> batch) {
      for (final v in batch) {
        if (v.bvid.isEmpty || existing.contains(v.bvid)) continue;
        if (_seenPool.add(v.bvid)) {
          _pool.add(v);
          added++;
        }
      }
    }

    // 1. User interest keyword recall via search.
    final interests = profile.interests;
    if (interests.isNotEmpty) {
      final keyword = interests[_interestCursor % interests.length];
      _interestCursor++;
      final nextPage = (_interestPages[keyword] ?? 0) + 1;
      try {
        final search = await api.search(keyword, nextPage);
        _interestPages[keyword] = nextPage;
        enqueue(search.items.map((e) => e.video));
      } catch (e) {
        lastError = e;
      }
    }

    // 2. High-weight watch seed recall via related videos.
    final seeds = profile.seeds;
    if (seeds.isNotEmpty) {
      final seed = seeds.firstWhere(
        (bvid) => !_usedSeeds.contains(bvid),
        orElse: () => '',
      );
      if (seed.isNotEmpty) {
        _usedSeeds.add(seed);
        try {
          final rel = await api.related(seed);
          enqueue(rel.map((e) => e.video));
        } catch (e) {
          lastError = e;
        }
      }
    }

    // 3. Homepage recommendation fallback / exploration pool.
    if (added < 4 || _pool.length < 6) {
      try {
        final feed = await api.recommendations(page + 1);
        page++;
        enqueue(feed.items.map((e) => e.video));
      } catch (e) {
        lastError = e;
      }
    }

    _recalledForRevision = true;
    if (_pool.isEmpty && lastError != null) {
      throw lastError;
    }
  }

  Future<Video> target(int delta) async {
    if (delta > 0) _syncRevision();
    final next = index + delta;
    if (next < 0) {
      throw const BiliException('已经是第一条推荐');
    }
    if (next < videos.length) {
      return videos[next];
    }

    final existing = videos.map((v) => v.bvid).toSet();
    if (!profile.hasSignals) {
      final feed = await api.recommendations(page + 1);
      page++;
      videos.addAll(
        feed.items.map((e) => e.video).where((v) => existing.add(v.bvid)),
      );
      if (next >= videos.length) {
        throw const BiliException('暂无新推荐，请稍后再试');
      }
      return videos[next];
    }

    // Personalized multi-source recall & re-ranking.
    final needsRecall =
        _pool.length < 4 ||
        (!_recalledForRevision &&
            (profile.interests.isNotEmpty || profile.seeds.isNotEmpty));
    if (needsRecall) {
      await _refill(existing);
    }
    _pool.removeWhere((v) => existing.contains(v.bvid));
    if (_pool.isEmpty) {
      await _refill(existing);
      _pool.removeWhere((v) => existing.contains(v.bvid));
    }
    if (_pool.isEmpty) {
      throw const BiliException('暂无新推荐，请稍后再试');
    }

    final lastOwner = videos[index].owner;
    final recentSet = profile.recent.toSet();
    int bestIndex = 0;
    double bestScore = double.negativeInfinity;
    for (int i = 0; i < _pool.length; i++) {
      final score = profile.scoreCandidate(
        _pool[i],
        lastOwner: lastOwner,
        recentSet: recentSet,
      );
      if (score > bestScore) {
        bestScore = score;
        bestIndex = i;
      }
    }
    final chosen = _pool.removeAt(bestIndex);
    videos.add(chosen);
    return chosen;
  }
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
