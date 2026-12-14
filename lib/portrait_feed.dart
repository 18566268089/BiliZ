import 'bili_api.dart';
import 'models.dart';

class PortraitFeed {
  PortraitFeed(this.api, List<Video> initial, this.page, Video current)
    : videos = List.of(initial) {
    index = videos.indexWhere((v) => v.bvid == current.bvid);
    if (index < 0) {
      videos.insert(0, current);
      index = 0;
    }
  }
  final BiliApi api;
  final List<Video> videos;
  int page;
  late int index;
  Future<Video> target(int delta) async {
    final next = index + delta;
    if (next < 0) {
      throw const BiliException('已经是第一条推荐');
    }
    if (next >= videos.length) {
      final seen = videos.map((v) => v.bvid).toSet();
      final feed = await api.recommendations(page + 1);
      page++;
      videos.addAll(
        feed.items.map((e) => e.video).where((v) => seen.add(v.bvid)),
      );
      if (next >= videos.length) {
        throw const BiliException('暂无新推荐，请稍后再试');
      }
    }
    return videos[next];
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
