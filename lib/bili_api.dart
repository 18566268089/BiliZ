import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'community_data.dart';
import 'lyrics.dart';
import 'models.dart';

class BiliApi with ChangeNotifier {
  BiliApi({HttpClientAdapter? adapter}) {
    if (adapter != null) _http.httpClientAdapter = adapter;
  }

  final _http = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'Referer': 'https://www.bilibili.com/',
        'User-Agent': 'Mozilla/5.0',
      },
    ),
  );
  final _storage = const FlutterSecureStorage();
  String _cookie = '';
  int? uid;
  String? name;
  String? _wbiRaw;
  DateTime? _wbiAt;
  static const _wbiTtl = Duration(hours: 4);

  void _invalidateWbi() {
    _wbiRaw = null;
    _wbiAt = null;
  }

  Future<void> restore() async {
    _cookie = await _storage.read(key: 'bili_session') ?? '';
    if (_cookie.isNotEmpty) await account();
  }

  Future<Map<String, dynamic>> _get(
    String url, [
    Map<String, dynamic>? query,
    String? candidateSession,
    bool guestKeys = false,
  ]) async {
    final data = await _data(url, query, candidateSession, guestKeys);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<List<VideoCard>> related(String bvid) async {
    final data = await _data(
      'https://api.bilibili.com/x/web-interface/archive/related',
      {'bvid': bvid},
    );
    return parseCards(data).where((card) => card.video.bvid != bvid).toList();
  }

  Future<Object?> _data(
    String url, [
    Map<String, dynamic>? query,
    String? candidateSession,
    bool guestKeys = false,
  ]) async {
    final response = await _http.get<Map<String, dynamic>>(
      url,
      queryParameters: query,
      options: Options(headers: {'Cookie': candidateSession ?? _cookie}),
    );
    final result = response.data;
    if (result == null) throw const BiliException('服务器返回了空响应');
    if (result['code'] != 0 &&
        !(guestKeys &&
            result['code'] == -101 &&
            result['data']?['wbi_img'] is Map)) {
      if (result['code'] == -101) {
        if (candidateSession == null && (uid != null || name != null)) {
          uid = null;
          name = null;
          _invalidateWbi();
          notifyListeners();
        }
        throw const BiliException('登录已过期，请重新登录');
      }
      throw BiliException(
        'B站请求失败（${result['code']}）：${result['message'] ?? '请稍后重试'}',
      );
    }
    return result['data'];
  }

  Future<void> account() async {
    final data = await _get('https://api.bilibili.com/x/web-interface/nav');
    if (data['isLogin'] != true) throw const BiliException('请先登录B站');
    uid = data['mid'] as int;
    name = data['uname'] as String;
    notifyListeners();
  }

  Future<bool> acceptSession(String cookie, {bool Function()? isActive}) async {
    // Validate a candidate without changing the current account on failure.
    final data = await _get(
      'https://api.bilibili.com/x/web-interface/nav',
      null,
      cookie,
    );
    if (data['isLogin'] != true) {
      throw const BiliException('登录尚未完成');
    }
    final accountId = data['mid'] as int;
    final accountName = data['uname'] as String;
    if (isActive != null && !isActive()) return false;
    await _storage.write(key: 'bili_session', value: cookie);
    _cookie = cookie;
    uid = accountId;
    name = accountName;
    _invalidateWbi();
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    _cookie = '';
    uid = null;
    name = null;
    _invalidateWbi();
    await _storage.delete(key: 'bili_session');
    notifyListeners();
  }

  Future<Map<String, dynamic>> createQr() => _get(
    'https://passport.bilibili.com/x/passport-login/web/qrcode/generate',
  );

  Future<int> pollQr(String key) async {
    // No credentials or QR tokens are logged. Only official Bilibili endpoints are used.
    final response = await _http.get<Map<String, dynamic>>(
      'https://passport.bilibili.com/x/passport-login/web/qrcode/poll',
      queryParameters: {'qrcode_key': key},
    );
    final body = response.data;
    if (body == null || body['code'] != 0) {
      throw const BiliException('登录检查失败，请刷新二维码');
    }
    final data = Map<String, dynamic>.from(body['data'] as Map);
    final code = data['code'] as int;
    if (code == 0) {
      final cookies = <String, String>{};
      for (final value in response.headers['set-cookie'] ?? <String>[]) {
        final pair = value.split(';').first;
        final split = pair.indexOf('=');
        if (split > 0) {
          cookies[pair.substring(0, split)] = pair.substring(split + 1);
        }
      }
      // Some responses carry the session in the official redirect URL instead.
      final redirect = Uri.tryParse(data['url'] as String? ?? '');
      for (final key in [
        'SESSDATA',
        'bili_jct',
        'DedeUserID',
        'DedeUserID__ckMd5',
        'sid',
      ]) {
        final value = redirect?.queryParameters[key];
        if (!cookies.containsKey(key) && value != null) {
          cookies[key] = Uri.encodeComponent(value);
        }
      }
      if (!cookies.containsKey('SESSDATA')) {
        throw const BiliException('未获取到登录凭据，请重新扫码');
      }
      _cookie = cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
      await account();
      await _storage.write(key: 'bili_session', value: _cookie);
    }
    return code;
  }

  Future<List<FavoriteFolder>> folders() async {
    if (uid == null) throw const BiliException('请先登录');
    final data = await _get(
      'https://api.bilibili.com/x/v3/fav/folder/created/list-all',
      {'up_mid': uid},
    );
    return [
      for (final item in (data['list'] as List? ?? []))
        FavoriteFolder(
          item['id'] as int,
          item['title'] as String,
          item['media_count'] as int? ?? 0,
          cover: item['cover'] as String? ?? '',
        ),
    ];
  }

  Future<List<FavoriteFolder>> subscribedFolders() async {
    if (uid == null) return const [];
    final results = <FavoriteFolder>[];
    for (int page = 1; page <= 5; page++) {
      final data = await _get(
        'https://api.bilibili.com/x/v3/fav/folder/collected/list',
        {'pn': page, 'ps': 20, 'up_mid': uid, 'platform': 'web'},
      );
      final list = (data['list'] as List? ?? []).whereType<Map>().toList();
      for (final item in list) {
        final id = item['id'];
        final title = item['title'];
        if (id is! int || title is! String) continue;
        // Skip invalid / deleted collections (attr & 1 == 1 or media_count <= 0).
        if ((item['media_count'] as int? ?? 0) <= 0) continue;
        results.add(
          FavoriteFolder(
            id,
            title,
            item['media_count'] as int? ?? 0,
            cover: item['cover'] as String? ?? '',
            subscribed: true,
          ),
        );
      }
      if (data['has_more'] != true || list.isEmpty) break;
    }
    return results;
  }

  Future<List<Video>> watchLater() async {
    if (uid == null) throw const BiliException('请先登录');
    final data = await _get(
      'https://api.bilibili.com/x/v2/history/toview/web',
    );
    return parseWatchLater(data);
  }

  Future<HistoryPage> history({int max = 0, int viewAt = 0}) async {
    if (uid == null) throw const BiliException('请先登录');
    final data = await _get(
      'https://api.bilibili.com/x/web-interface/history/cursor',
      {
        'ps': 20,
        'business': 'archive',
        if (max > 0) 'max': max,
        if (viewAt > 0) 'view_at': viewAt,
      },
    );
    return parseHistoryPage(data);
  }

  Future<FavoritePage> favorites(int folder, int page) async {
    final data = await _get('https://api.bilibili.com/x/v3/fav/resource/list', {
      'media_id': folder,
      'pn': page,
      'ps': 20,
      'platform': 'web',
    });
    final videos = <Video>[];
    for (final item in (data['medias'] as List? ?? [])) {
      if (item['type'] != 2 ||
          item['bvid'] == null ||
          item['title'] == '已失效视频') {
        continue;
      }
      videos.add(
        Video(
          bvid: item['bvid'] as String,
          title: item['title'] as String,
          cover: item['cover'] as String? ?? '',
          owner: item['upper']?['name'] as String? ?? '',
          durationSeconds: int.tryParse('${item['duration']}') ?? 0,
          partCount: int.tryParse('${item['page']}') ?? 0,
        ),
      );
    }
    return FavoritePage(videos, data['has_more'] == true);
  }

  Future<ReplyPage> replies(
    int aid, {
    required bool latest,
    String offset = '',
    int? root,
  }) async {
    final data = root == null
        ? await _signed('v2/reply/wbi/main', {
            'oid': aid,
            'type': 1,
            'mode': latest ? 2 : 3,
            'pagination_str': jsonEncode({'offset': offset}),
            'plat': 1,
            'web_location': 1315875,
          })
        : await _get('https://api.bilibili.com/x/v2/reply/reply', {
            'oid': aid,
            'type': 1,
            'root': root,
            'pn': int.tryParse(offset) ?? 1,
            'ps': 20,
          });
    return parseReplyPage(data, offset, root != null);
  }

  Future<List<Bullet>> bullets(int aid, int cid, int segment) async {
    final response = await _http.get<List<int>>(
      'https://api.bilibili.com/x/v2/dm/web/seg.so',
      queryParameters: {
        'type': 1,
        'oid': cid,
        'pid': aid,
        'segment_index': segment,
      },
      options: Options(
        responseType: ResponseType.bytes,
        headers: {'Cookie': _cookie},
      ),
    );
    final bytes = response.data ?? [];
    if (bytes.isNotEmpty && bytes.first == 123) {
      throw const BiliException('弹幕暂不可用，请检查登录状态');
    }
    return decodeBullets(bytes);
  }

  Future<Map> _post(String path, Map<String, dynamic> fields) async {
    final csrf = RegExp(
      r'(?:^|;\s*)bili_jct=([^;]+)',
    ).firstMatch(_cookie)?.group(1);
    if (uid == null || csrf == null) {
      throw const BiliException('请在收藏页重新登录 B 站后再操作');
    }
    final session = _cookie;
    final bullet = path == 'v2/dm/post';
    final query = bullet
        ? await _signedQuery({'web_location': 1315873, 'csrf': csrf})
        : null;
    if (session != _cookie || uid == null) {
      throw const BiliException('登录状态已变化，请重新确认账号');
    }
    final response = await _http.post<Map<String, dynamic>>(
      'https://api.bilibili.com/x/$path',
      queryParameters: query,
      data: {...fields, 'csrf': csrf},
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        followRedirects: false,
        headers: {
          'Cookie': session,
          'Origin': 'https://www.bilibili.com',
          if (bullet)
            'Referer': 'https://www.bilibili.com/video/av${fields['aid']}/',
        },
      ),
    );
    final body = response.data;
    if (body?['code'] != 0) {
      if (bullet) {
        final code = body?['code'];
        final message = switch (code) {
          -101 || -111 => '登录凭据失效，请在收藏页重新登录 B 站',
          -352 || -412 => '请先在 B 站完成安全验证',
          36703 => '发送过快，请稍后再试',
          36705 => '账号等级不足，暂时无法发送弹幕',
          36711 => '该视频禁止发送弹幕',
          36712 => '当前账号发送弹幕最多 20 字',
          36714 => '弹幕时间无效，请调整播放位置后重试',
          _ => body?['message']?.toString() ?? '弹幕接口返回异常',
        };
        throw BiliException(code == null ? message : '$message（$code）');
      }
      throw BiliException(body?['message']?.toString() ?? '操作未成功');
    }
    return body?['data'] is Map ? body!['data'] as Map : {};
  }

  Future<void> like(int aid, Reply item) async {
    await _post('v2/reply/action', {
      'type': 1,
      'oid': aid,
      'rpid': item.id,
      'action': item.liked ? 0 : 1,
    });
  }

  Future<void> comment(int aid, String text, {int? root, int? parent}) async {
    final result = await _post('v2/reply/add', {
      'type': 1,
      'oid': aid,
      'message': text,
      'plat': 1,
      'root': ?root,
      'parent': ?parent,
    });
    if (result['need_captcha'] == true || result['need_captcha'] == 1) {
      throw const BiliException('评论需要额外验证，请前往 B 站确认');
    }
  }

  Future<void> sendBullet(int aid, int cid, int ms, String text) async {
    if (aid <= 0 || cid <= 0) {
      throw const BiliException('视频信息不完整，请重新打开视频');
    }
    try {
      await _post('v2/dm/post', {
        'type': 1,
        'oid': cid,
        'aid': aid,
        'msg': text,
        'progress': ms < 0 ? 0 : ms,
        'color': 16777215,
        'fontsize': 25,
        'mode': 1,
        'pool': 0,
        'plat': 1,
        'rnd': DateTime.now().microsecondsSinceEpoch,
      });
    } on DioException catch (e) {
      // Do not expose request URLs, session credentials or the draft in errors.
      final status = e.response?.statusCode;
      throw BiliException(switch (status) {
        401 => '登录已失效，请重新登录 B 站',
        403 || 412 => 'B 站拒绝了请求，请检查登录状态或完成验证（HTTP $status）',
        429 => '请求过于频繁，请稍后再试（HTTP 429）',
        null => '未收到有效响应，发送结果未知，请检查网络后确认',
        _ => '弹幕请求异常（HTTP $status），请稍后再试',
      });
    }
  }

  Future<List<Video>> parts(Video video) async => (await detail(video)).parts;
  Future<WatchInfo> detail(Video video) async => parseDetail(
    await _get('https://api.bilibili.com/x/web-interface/view', {
      'bvid': video.bvid,
    }),
    video,
  );

  Future<Creator> creator(int mid) async {
    final data = await _get('https://api.bilibili.com/x/web-interface/card', {
      'mid': mid,
    });
    final card = data['card'];
    return (
      fans: _number(data['follower'] ?? card?['fans']),
      bio: (card?['sign'] ?? '').toString().trim(),
      face: (card?['face'] ?? '').toString(),
    );
  }

  Future<Works> works(int mid, int page, {bool popular = false}) async {
    final data = await _signed('space/wbi/arc/search', {
      'mid': mid,
      'pn': page,
      'ps': 30,
      'order': popular ? 'click' : 'pubdate',
      'tid': 0,
      'keyword': '',
      'platform': 'web',
    });
    return parseWorks(data, mid);
  }

  Future<FolderMembership> membership(int aid) async {
    if (uid == null) {
      throw const BiliException('请先在收藏页登录 B 站');
    }
    final data = await _get(
      'https://api.bilibili.com/x/v3/fav/folder/created/list-all',
      {'up_mid': uid, 'type': 2, 'rid': aid},
    );
    final rows = (data['list'] as List? ?? []).whereType<Map>().where(
      (m) => _number(m['id']) > 0,
    );
    if (rows.any((m) => !m.containsKey('fav_state'))) {
      throw const BiliException('暂时无法确认收藏状态，请重试');
    }
    return (
      folders: [
        for (final m in rows)
          FavoriteFolder(
            _number(m['id']),
            m['title'] ?? '',
            _number(m['media_count']),
          ),
      ],
      selected: {
        for (final m in rows)
          if (_number(m['fav_state']) == 1) _number(m['id']),
      },
    );
  }

  Future<void> setMembership(int aid, Set<int> before, Set<int> after) async {
    final add = after.difference(before), remove = before.difference(after);
    if (add.isEmpty && remove.isEmpty) {
      return;
    }
    await _post('v3/fav/resource/deal', {
      'rid': aid,
      'type': 2,
      'add_media_ids': add.join(','),
      'del_media_ids': remove.join(','),
      'platform': 'web',
    });
  }

  Future<Feed> recommendations(int page) async {
    try {
      final data = await _signed('web-interface/wbi/index/top/feed/rcmd', {
        'fresh_type': 3,
        'version': 1,
        'ps': 14,
        'fresh_idx': page,
        'fresh_idx_1h': page,
        'feed_version': 'V8',
        'homepage_ver': 1,
        'brush': page,
      });
      final items = parseCards(data['item']);
      if (items.isNotEmpty) {
        return (items: items, popular: false);
      }
    } on Exception {
      // The public popular feed is labeled separately when personal recommendations fail.
    }
    return popularVideos(page);
  }

  Future<Feed> popularVideos(int page) async {
    final data = await _get(
      'https://api.bilibili.com/x/web-interface/popular',
      {'pn': page, 'ps': 20},
    );
    return (items: parseCards(data['list']), popular: true);
  }

  Future<SearchPage> search(
    String keyword,
    int page, {
    String order = 'totalrank',
  }) async {
    final data = await _signed('web-interface/wbi/search/type', {
      'search_type': 'video',
      'keyword': keyword.trim(),
      'order': order,
      'page': page,
      'page_size': 20,
    });
    final items = parseCards(data['result']);
    return (
      items: items,
      more: items.isNotEmpty && page < _number(data['numPages']),
    );
  }

  Future<void> reportHistory(int aid, int cid, int playedSeconds) async {
    if (uid == null || aid <= 0 || cid <= 0 || playedSeconds < 5) return;
    await _post('click-interface/web/heartbeat', {
      'aid': aid,
      'cid': cid,
      'played_time': playedSeconds,
    });
  }

  Future<Lyrics?> subtitles(String bvid, int cid) async {
    if (bvid.isEmpty || cid <= 0) return null;
    final data = await _signed('player/wbi/v2', {'bvid': bvid, 'cid': cid});
    final list = (data['subtitle']?['subtitles'] as List? ?? [])
        .whereType<Map>()
        .where((m) => (m['subtitle_url'] ?? '').toString().trim().isNotEmpty)
        .toList();
    if (list.isEmpty) return null;
    Map picked = list.first;
    for (final m in list) {
      final lan = (m['lan'] ?? '').toString().toLowerCase();
      if (lan == 'zh-cn' || lan == 'ai-zh' || lan.startsWith('zh')) {
        picked = m;
        break;
      }
    }
    var url = picked['subtitle_url'].toString().trim();
    if (url.startsWith('//')) url = 'https:$url';
    if (!url.startsWith('https://') && !url.startsWith('http://')) return null;
    final res = await _http.get<dynamic>(
      url,
      options: Options(headers: {'Cookie': _cookie}),
    );
    final body = res.data is String ? jsonDecode(res.data as String) : res.data;
    if (body is! Map) return null;
    return parseBiliSubtitle(body);
  }

  Future<Map<String, dynamic>> _signed(
    String path,
    Map<String, dynamic> params,
  ) async {
    final usedCache = _wbiRaw != null;
    try {
      return await _get(
        'https://api.bilibili.com/x/$path',
        await _signedQuery(params),
      );
    } on BiliException {
      if (!usedCache) rethrow;
      _invalidateWbi();
      return _get(
        'https://api.bilibili.com/x/$path',
        await _signedQuery(params, refresh: true),
      );
    }
  }

  Future<Map<String, dynamic>> _signedQuery(
    Map<String, dynamic> params, {
    bool refresh = false,
  }) async {
    final now = DateTime.now();
    if (!refresh &&
        _wbiRaw != null &&
        _wbiAt != null &&
        now.difference(_wbiAt!) < _wbiTtl) {
      return signWbi(params, _wbiRaw!);
    }
    final nav = await _get(
      'https://api.bilibili.com/x/web-interface/nav',
      null,
      null,
      true,
    );
    final images = nav['wbi_img'];
    if (images is! Map ||
        images['img_url'] is! String ||
        images['sub_url'] is! String) {
      throw const BiliException('未获取到 B 站签名参数，请稍后重试');
    }
    String stem(String url) =>
        Uri.tryParse(url)?.path.split('/').last.split('.').first ?? '';
    final raw = stem(images['img_url']) + stem(images['sub_url']);
    _wbiRaw = raw;
    _wbiAt = now;
    return signWbi(params, raw);
  }

  Future<Map<String, dynamic>> _playData(Video video, {int qn = 64}) {
    if (video.cid == null) {
      throw const BiliException('缺少分P信息，请重新添加视频');
    }
    return _signed('player/wbi/playurl', {
      'bvid': video.bvid,
      'cid': video.cid,
      'fnval': 4048,
      'fnver': 0,
      'fourk': 1,
      'qn': qn,
    });
  }

  Future<StreamPair> streams(Video video, {int qn = 64}) async =>
      parseStreams(await _playData(video, qn: qn), preferredQn: qn);
  Future<Uri> audio(Video video, {bool forScan = false}) async =>
      _audio(await _playData(video), forScan);
}

typedef HistoryPage = ({
  List<Video> videos,
  int max,
  int viewAt,
  bool hasMore,
});

typedef StreamPair = ({Uri video, Uri audio});
typedef VideoCard = ({Video video, int views});
typedef Feed = ({List<VideoCard> items, bool popular});
typedef SearchPage = ({List<VideoCard> items, bool more});
typedef Creator = ({int fans, String bio, String face});
typedef FolderMembership = ({List<FavoriteFolder> folders, Set<int> selected});
typedef Works = ({
  int total,
  List<Video> videos,
  List<int> dates,
  List<int> views,
});
Works parseWorks(Map data, int mid) {
  final rows = (data['list']?['vlist'] as List? ?? []).whereType<Map>().where(
    (m) => m['mid'] == null || _number(m['mid']) == mid,
  );
  final dates = {for (final row in rows) row['bvid']: _number(row['created'])};
  final cards = parseCards(rows.toList());
  final videos = cards.map((v) => v.video).toList();
  return (
    total: _number(data['page']?['count']),
    videos: videos,
    views: [for (final card in cards) card.views],
    dates: [for (final v in videos) dates[v.bvid] ?? 0],
  );
}

typedef WatchInfo = ({
  int published,
  String face,
  int aid,
  int author,
  int comments,
  int bullets,
  List<Video> parts,
  int views,
  String date,
  String description,
});

int _number(dynamic value) => int.tryParse('$value') ?? 0;
List<VideoCard> parseCards(dynamic list) {
  final seen = <String>{};
  final results = <VideoCard>[];
  for (final row in (list as List? ?? []).whereType<Map>()) {
    final id = row['bvid'];
    if (id is! String ||
        !id.startsWith('BV') ||
        row['is_ad'] == true ||
        !seen.add(id)) {
      continue;
    }
    final title = (row['title'] ?? '')
        .toString()
        .replaceAll(RegExp('<[^>]*>'), '')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    final seconds = '${row['duration']}'
        .split(':')
        .fold<int>(0, (sum, n) => sum * 60 + _number(n));
    results.add((
      video: Video(
        bvid: id,
        title: title,
        cover: row['pic'] ?? '',
        owner: row['owner']?['name'] ?? row['author'] ?? '',
        durationSeconds: seconds,
      ),
      views: _number(row['stat']?['view'] ?? row['play']),
    ));
  }
  return results;
}

WatchInfo parseDetail(Map<String, dynamic> data, Video video) {
  final pages = data['pages'] as List? ?? [];
  final parts = [
    for (final page in pages)
      if (page['cid'] is int)
        Video(
          bvid: video.bvid,
          title: data['title'] ?? video.title,
          cover: data['pic'] ?? video.cover,
          owner: data['owner']?['name'] ?? video.owner,
          cid: page['cid'],
          part: pages.length > 1 ? page['part'] ?? '' : '',
          durationSeconds: _number(page['duration']),
          partCount: pages.length,
        ),
  ];
  if (parts.isEmpty) {
    throw const BiliException('视频暂无可用分 P');
  }
  final time = _number(data['pubdate']);
  return (
    published: time,
    face: data['owner']?['face'] ?? '',
    aid: _number(data['aid']),
    author: _number(data['owner']?['mid']),
    comments: _number(data['stat']?['reply']),
    bullets: _number(data['stat']?['danmaku']),
    parts: parts,
    views: _number(data['stat']?['view']),
    date: time == 0
        ? ''
        : DateTime.fromMillisecondsSinceEpoch(
            time * 1000,
          ).toString().split(' ').first,
    description: (data['desc'] ?? '').toString().trim(),
  );
}

List<Video> parseWatchLater(Map<String, dynamic> data) {
  final videos = <Video>[];
  final seen = <String>{};
  for (final row in (data['list'] as List? ?? []).whereType<Map>()) {
    final bvid = row['bvid'];
    if (bvid is! String || !bvid.startsWith('BV') || !seen.add(bvid)) continue;
    videos.add(
      Video(
        bvid: bvid,
        title: (row['title'] ?? '').toString(),
        cover: (row['pic'] ?? '').toString(),
        owner: (row['owner']?['name'] ?? '').toString(),
        cid: row['cid'] is int ? row['cid'] as int : null,
        durationSeconds: _number(row['duration']),
        partCount: _number(row['videos']),
      ),
    );
  }
  return videos;
}

HistoryPage parseHistoryPage(Map<String, dynamic> data) {
  final videos = <Video>[];
  final seen = <String>{};
  for (final row in (data['list'] as List? ?? []).whereType<Map>()) {
    final history = row['history'];
    if (history is! Map || history['business'] != 'archive') continue;
    final bvid = history['bvid'];
    if (bvid is! String || !bvid.startsWith('BV') || !seen.add(bvid)) continue;
    videos.add(
      Video(
        bvid: bvid,
        title: (row['title'] ?? '').toString(),
        cover: (row['cover'] ?? '').toString(),
        owner: (row['author_name'] ?? '').toString(),
        cid: history['cid'] is int ? history['cid'] as int : null,
        durationSeconds: _number(row['duration']),
        partCount: _number(row['videos']),
      ),
    );
  }
  final cursor = data['cursor'];
  final nextMax = cursor is Map ? _number(cursor['max']) : 0;
  final nextViewAt = cursor is Map ? _number(cursor['view_at']) : 0;
  return (
    videos: videos,
    max: nextMax,
    viewAt: nextViewAt,
    hasMore: videos.isNotEmpty && nextMax > 0 && nextViewAt > 0,
  );
}

Lyrics? parseBiliSubtitle(Map data) {
  final rows = data['body'];
  if (rows is! List) return null;
  final cues = <Cue>[];
  for (final row in rows.whereType<Map>()) {
    final content = (row['content'] ?? '').toString().trim();
    final from = row['from'];
    final to = row['to'];
    if (content.isEmpty || from is! num || to is! num) continue;
    final start = (from * 1000).round();
    final end = (to * 1000).round();
    if (start >= 0 && end > start) {
      cues.add(Cue(content, start, end));
    }
  }
  return cues.isEmpty ? null : Lyrics(cues);
}

StreamPair parseStreams(Map<String, dynamic> data, {int preferredQn = 64}) {
  final videos =
      (data['dash']?['video'] as List? ?? [])
          .whereType<Map>()
          .where(
            (v) =>
                '${v['codecs']}'.startsWith('avc1') &&
                _number(v['id']) <= 80 &&
                '${v['baseUrl'] ?? v['base_url']}'.startsWith('https://'),
          )
          .toList()
        ..sort((a, b) => _number(b['id']).compareTo(_number(a['id'])));
  if (videos.isEmpty) {
    throw const BiliException('没有可用的 H.264 视频流，请检查账号权限或切换到音频');
  }
  final best = videos.firstWhere(
    (v) => _number(v['id']) <= preferredQn,
    orElse: () => videos.last,
  );
  return (
    video: Uri.parse(best['baseUrl'] ?? best['base_url']),
    audio: _audio(data, false),
  );
}

Uri _audio(Map<String, dynamic> data, bool forScan) {
  final tracks = List<Map<String, dynamic>>.from(
    (data['dash']?['audio'] as List? ?? []).map(
      (e) => Map<String, dynamic>.from(e as Map),
    ),
  );
  if (tracks.isEmpty) throw const BiliException('该视频没有可用的独立音轨，或当前账号无播放权限');
  tracks.sort(
    (a, b) => (b['bandwidth'] as num).compareTo(a['bandwidth'] as num),
  );
  // Prefer a smaller AAC rendition for transcription without changing playback quality.
  final selected = forScan
      ? tracks.reversed.firstWhere(
          (t) => t['codecs'].toString().startsWith('mp4a'),
          orElse: () => tracks.last,
        )
      : tracks.first;
  final url = (selected['baseUrl'] ?? selected['base_url']) as String?;
  final uri = Uri.tryParse(url ?? '');
  if (uri == null || !uri.hasAuthority || uri.scheme != 'https') {
    throw const BiliException('音频地址无效');
  }
  return uri;
}

Map<String, dynamic> signWbi(
  Map<String, dynamic> input,
  String raw, {
  int? timestamp,
}) {
  const table = [
    46,
    47,
    18,
    2,
    53,
    8,
    23,
    32,
    15,
    50,
    10,
    31,
    58,
    3,
    45,
    35,
    27,
    43,
    5,
    49,
    33,
    9,
    42,
    19,
    29,
    28,
    14,
    39,
    12,
    38,
    41,
    13,
    37,
    48,
    7,
    16,
    24,
    55,
    40,
    61,
    26,
    17,
    0,
    1,
    60,
    51,
    30,
    4,
    22,
    25,
    54,
    21,
    56,
    59,
    6,
    63,
    57,
    62,
    11,
    36,
    20,
    34,
    44,
    52,
  ];
  if (raw.length < 64) throw const BiliException('B站签名参数异常');
  final mixin = table.map((i) => raw[i]).join().substring(0, 32);
  final values = <String, dynamic>{
    ...input,
    'wts': timestamp ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
  };
  final keys = values.keys.toList()..sort();
  final sorted = <String, dynamic>{
    for (final key in keys)
      key: values[key].toString().replaceAll(RegExp(r"[!'()*]"), ''),
  };
  final query = sorted.entries
      .map(
        (e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value as String)}',
      )
      .join('&');
  sorted['w_rid'] = md5.convert(utf8.encode(query + mixin)).toString();
  return sorted;
}
