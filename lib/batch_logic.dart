import 'models.dart';

/// The browser's pages contain video identities, whereas a playlist contains
/// individual parts. Keep them separate so selection and dedup stay correct.
class FavoritePager {
  final List<Video> videos = [];
  final Set<String> _ids = {};
  int page = 0;
  bool hasMore = true;

  Future<void> next(Future<FavoritePage> Function(int) fetch) async {
    if (!hasMore) return;
    final result = await fetch(page + 1);
    videos.addAll(result.videos.where((v) => _ids.add(v.bvid)));
    page++;
    hasMore = result.hasMore;
  }

  Future<bool> complete(
    Future<FavoritePage> Function(int) fetch, {
    required bool Function() continueLoading,
    void Function()? onPage,
    int maxPages = 2000,
  }) async {
    while (hasMore) {
      if (!continueLoading()) return false;
      if (page >= maxPages) throw const BiliException('收藏夹分页异常，请刷新后重试');
      await next(fetch);
      onPage?.call();
    }
    return continueLoading();
  }
}

class ImportResult {
  final List<Video> added = [];
  final Map<String, Set<String>> resolved = {};
  final List<Video> failed = [];
  String? firstError;
  int duplicates = 0, processed = 0;
}

Future<ImportResult> importVideos(
  Iterable<Video> videos,
  Iterable<Video> existing,
  Future<List<Video>> Function(Video) resolve, {
  required bool Function() continueLoading,
  void Function(int)? onProgress,
}) async {
  final keys = existing.map((v) => v.key).toSet();
  final result = ImportResult();
  final seen = <String>{};
  for (final video in videos) {
    if (!continueLoading()) break;
    if (!seen.add(video.bvid)) continue;
    try {
      final parts = await resolve(video);
      if (parts.isEmpty) throw const BiliException('该视频没有可用分P');
      result.resolved[video.bvid] = parts.map((part) => part.key).toSet();
      for (final part in parts) {
        if (keys.add(part.key)) {
          result.added.add(part);
        } else {
          result.duplicates++;
        }
      }
    } catch (error) {
      result.failed.add(video);
      if (error is BiliException) result.firstError ??= error.message;
    }
    result.processed++;
    onProgress?.call(result.processed);
  }
  return result;
}

class QueueRemoval {
  const QueueRemoval(this.remaining, this.index, this.removedCurrent);
  final List<Video> remaining;
  final int index;
  final bool removedCurrent;
}

QueueRemoval removeFromQueue(List<Video> tracks, int index, Set<String> keys) {
  final current = index >= 0 && index < tracks.length
      ? tracks[index].key
      : null;
  final remaining = tracks.where((track) => !keys.contains(track.key)).toList();
  final newIndex = current == null
      ? -1
      : remaining.indexWhere((track) => track.key == current);
  return QueueRemoval(remaining, newIndex, current != null && newIndex < 0);
}
