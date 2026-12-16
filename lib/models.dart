class Video {
  const Video({
    required this.bvid,
    required this.title,
    this.cover = '',
    this.owner = '',
    this.cid,
    this.part = '',
    this.durationSeconds = 0,
    this.partCount = 0,
  });
  final String bvid, title, cover, owner, part;
  final int? cid;
  final int durationSeconds, partCount;
  String get key => '$bvid:${cid ?? 0}';
  String get label => part.isEmpty ? title : '$title · $part';
  factory Video.fromJson(Map<String, dynamic> v) => Video(
    bvid: v['bvid'] as String,
    title: v['title'] as String,
    cover: v['cover'] as String? ?? '',
    owner: v['owner'] as String? ?? '',
    cid: v['cid'] as int?,
    part: v['part'] as String? ?? '',
    durationSeconds: v['durationSeconds'] as int? ?? 0,
    partCount: v['partCount'] as int? ?? 0,
  );
  Map<String, dynamic> toJson() => {
    'bvid': bvid,
    'title': title,
    'cover': cover,
    'owner': owner,
    'cid': cid,
    'part': part,
    'durationSeconds': durationSeconds,
    'partCount': partCount,
  };
}

class FavoriteFolder {
  const FavoriteFolder(
    this.id,
    this.title,
    this.count, {
    this.cover = '',
    this.subscribed = false,
  });
  final int id, count;
  final String title;
  final String cover;
  final bool subscribed;
}

class FavoritePage {
  const FavoritePage(this.videos, this.hasMore);
  final List<Video> videos;
  final bool hasMore;
}

class BiliException implements Exception {
  const BiliException(this.message);
  final String message;
  @override
  String toString() => message;
}
