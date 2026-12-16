import 'app_settings.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'lyrics.dart';
import 'groq_check.dart';
import 'player.dart';
import 'ui_components.dart';

Future<bool> confirm(
  BuildContext context,
  String title,
  String description,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class LyricPane extends StatefulWidget {
  const LyricPane({super.key, required this.player, required this.item});
  final BiliPlayer player;
  final MediaItem item;
  @override
  State<LyricPane> createState() => LyricPaneState();
}

class LyricPaneState extends State<LyricPane> {
  final prefs = SharedPreferencesAsync();
  final scroll = ScrollController();
  Lyrics? doc;
  bool manual = false, ready = false;
  int previous = -2;
  late final MediaItem target = widget.item;
  late final BiliPlayer player = widget.player;
  late NavigatorState nav;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    nav = Navigator.of(context);
  }

  String get storage => 'lyrics.v1.${target.id}';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void message(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> load() async {
    try {
      final raw = await prefs.getString(storage);
      if (raw != null) doc = Lyrics.decode(raw);
    } catch (_) {
      message('歌词读取失败，可重新导入');
    }
    if (mounted) setState(() => ready = true);
    if (doc == null) {
      await _tryAutoSubtitle();
    }
  }

  Future<void> _tryAutoSubtitle() async {
    final track = player.tracks
        .where((v) => v.key == target.id)
        .firstOrNull;
    if (track == null || track.cid == null) return;
    try {
      final fetched = await player.api.subtitles(track.bvid, track.cid!);
      if (fetched != null && mounted && doc == null) {
        await save(fetched);
      }
    } catch (_) {
      /* Auto-fetching Bilibili CC subtitles is best-effort. */
    }
  }

  Future<void> save(Lyrics value) async {
    try {
      await prefs.setString(storage, value.encode());
      if (mounted) {
        setState(() {
          doc = value;
          manual = false;
          previous = -2;
        });
      }
    } catch (_) {
      message('歌词保存失败，请检查可用空间');
    }
  }

  Future<void> edit(Lyrics value, {bool importing = false}) async {
    if (!nav.mounted) return;
    final result = await nav.push<Lyrics>(
      MaterialPageRoute(
        builder: (_) =>
            LyricEditor(value, player, target, importing, doc != null),
      ),
    );
    if (result != null) await save(result);
  }

  Future<void> choose() async {
    if (!ready) return;
    final originalTrack = player.tracks
        .where((v) => v.key == target.id)
        .firstOrNull;
    final source = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          children: [
            const Text(
              '导入歌词',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(target.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            for (final (i, icon, name, desc) in [
              (3, Icons.closed_caption_outlined, 'B 站字幕', '拉取当前视频自带的 CC / AI 字幕'),
              (0, Icons.graphic_eq, '扫描导入', 'Groq Whisper · 识别当前音频，需要 API Key'),
              (1, Icons.public, '联网导入', 'LRCLIB · 按歌曲名和歌手搜索'),
              (2, Icons.folder_open, '本地导入', 'LRC / SRT / VTT / TXT · 最大 2 MB'),
            ])
              ListTile(
                leading: Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(name),
                subtitle: Text(desc),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    );
    if (source == null || !nav.mounted) return;
    try {
      Lyrics? value;
      if (source == 3) {
        final track = originalTrack;
        if (track == null || track.cid == null) {
          message('当前曲目缺少分 P 信息');
          return;
        }
        value = await player.api.subtitles(track.bvid, track.cid!);
        if (value == null) {
          message('当前视频暂无 B 站自带字幕');
          return;
        }
      } else if (source == 2) {
        final raw = await const MethodChannel(
          'bili/lyrics',
        ).invokeMethod<String>('open');
        if (raw != null) value = Lyrics.parse(raw);
      } else {
        final track = originalTrack;
        if (track == null) return;
        value = await nav.push<Lyrics>(
          MaterialPageRoute(
            builder: (_) => ImportPage(
              source == 0,
              target.title,
              () => player.api.audio(track, forScan: true),
            ),
          ),
        );
      }
      if (value != null && nav.mounted) await edit(value, importing: true);
    } on FormatException catch (e) {
      message(e.message);
    } on PlatformException catch (e) {
      message(e.message ?? '无法读取文件');
    } catch (_) {
      message('导入失败，请检查文件格式');
    }
  }

  Future<void> adjust() async {
    final old = doc!;
    final result = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (_, refresh) {
          final ms = doc!.offset;
          void change(int next) {
            if (!mounted) {
              Navigator.pop(ctx);
              return;
            }
            setState(() {
              doc = old.shift(next);
              manual = false;
              previous = -2;
            });
            refresh(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '调整歌词时间轴',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${ms > 0 ? "+" : ""}${(ms / 1000).toStringAsFixed(3)} 秒',
                    style: TextStyle(
                      fontSize: 30,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  StreamBuilder<Duration>(
                    stream: AudioService.position,
                    builder: (_, s) {
                      final i = doc!.active(s.data?.inMilliseconds ?? 0);
                      return Text(
                        i < 0 ? '当前无字幕' : doc!.lines[i].text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      );
                    },
                  ),
                  for (final step in [500, 100])
                    Row(
                      children: [
                        for (final sign in [-1, 1])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: FilledButton.tonal(
                                onPressed: () => change(ms + step * sign),
                                child: Text(
                                  '${sign < 0 ? "提前" : "延后"} ${step / 1000}s',
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => change(0),
                        child: const Text('重置'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, ms),
                        child: const Text('保存调整'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    setState(() {
      doc = old;
      previous = -2;
    });
    if (result != null) await save(old.shift(result));
  }

  @override
  Widget build(BuildContext context) {
    final data = doc;
    if (!ready) return const Center(child: CircularProgressIndicator());
    if (data == null) {
      return Center(
        child: Text(
          '暂无歌词',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (_, box) => StreamBuilder<Duration>(
        stream: AudioService.position,
        builder: (_, s) {
          final i = data.active(s.data?.inMilliseconds ?? 0);
          final fontSize = const [17.0, 20.0, 23.0, 26.0][settings.lyricSize];
          final height =
              12 + MediaQuery.textScalerOf(context).scale(fontSize) * 3.7;
          if (!manual && i >= 0 && i != previous) {
            previous = i;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && scroll.hasClients && !manual) {
                scroll.animateTo(
                  (i * height).clamp(0.0, scroll.position.maxScrollExtent),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                );
              }
            });
          }
          return Stack(
            children: [
              NotificationListener<ScrollStartNotification>(
                onNotification: (e) {
                  if (e.dragDetails != null && data.timed && !manual) {
                    setState(() => manual = true);
                  }
                  return false;
                },
                child: ListView.builder(
                  controller: scroll,
                  itemCount: data.lines.length,
                  itemExtent: height,
                  padding: EdgeInsets.symmetric(
                    vertical: ((box.maxHeight - height) / 2).clamp(
                      0.0,
                      box.maxHeight,
                    ),
                  ),
                  itemBuilder: (_, j) {
                    final c = data.lines[j];
                    final active = i == j;
                    return InkWell(
                      onTap: c.start == null
                          ? null
                          : () {
                              setState(() {
                                manual = false;
                                previous = -2;
                              });
                              player.seek(
                                Duration(milliseconds: c.start! + data.offset),
                              );
                            },
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          color: active
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                        child: Text(
                          c.text,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: active ? fontSize : fontSize - 3,
                            height: 1.22,
                            color: active
                                ? Theme.of(context).colorScheme.primary
                                : data.timed
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : Theme.of(context).colorScheme.onSurface,
                            fontWeight: active
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (manual)
                Positioned(
                  right: 8,
                  bottom: 4,
                  child: ActionPill(
                    '回到当前行',
                    onTap: () => setState(() {
                      manual = false;
                      previous = -2;
                    }),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class ImportPage extends StatefulWidget {
  const ImportPage(this.scan, this.title, this.url, {super.key});
  final bool scan;
  final String title;
  final Future<Uri> Function() url;
  @override
  State<ImportPage> createState() => _ImportState();
}

class _ImportState extends State<ImportPage> {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(minutes: 3),
    ),
  );
  static const _storage = FlutterSecureStorage();
  static const _key = 'groq_api_key';
  bool remember = false;
  bool keyBusy = false;
  String? savedKey;
  final input = TextEditingController(), artist = TextEditingController();
  CancelToken? token;
  String status = '';
  List results = [];
  @override
  void initState() {
    super.initState();
    if (widget.scan) {
      keyBusy = true;
      _loadKey();
    } else {
      input.text = widget.title;
    }
  }

  Future<void> _loadKey() async {
    try {
      final value = await _storage.read(key: _key);
      if (!mounted) return;
      if (value != null && value.isNotEmpty) {
        savedKey = input.text = value;
        remember = true;
      }
    } catch (_) {
      status = '无法读取已保存的密钥，可手动输入';
    } finally {
      if (mounted) setState(() => keyBusy = false);
    }
  }

  Future<bool> _setRemember(bool enabled) async {
    final value = input.text.trim();
    setState(() => keyBusy = true);
    try {
      if (!enabled) {
        await _storage.delete(key: _key);
        savedKey = null;
      } else if (value.isNotEmpty && value != savedKey) {
        await _storage.write(key: _key, value: value);
        savedKey = value;
      }
      if (!mounted) return false;
      remember = enabled;
      status = '';
      return true;
    } catch (_) {
      status = enabled ? '密钥保存失败，请重试或取消记忆后扫描' : '删除失败，密钥可能仍保存在本机，请重试';
      return false;
    } finally {
      if (mounted) setState(() => keyBusy = false);
    }
  }

  @override
  void dispose() {
    token?.cancel();
    dio.close(force: true);
    input.dispose();
    artist.dispose();
    super.dispose();
  }

  Future<void> run() async {
    final q = input.text.trim();
    if (q.isEmpty || token != null) {
      setState(() => status = widget.scan ? '请输入 Groq API Key' : '请输入歌名');
      return;
    }
    if (widget.scan) {
      if (!await confirm(
            context,
            '确认上传当前音频？',
            '将「${widget.title}」的完整音轨发送给 Groq 识别，可能产生 API 费用。请确认有权上传。停止后已上传的数据无法撤回。',
            '同意并扫描',
          ) ||
          !mounted) {
        return;
      }
      if (remember && q != savedKey && !await _setRemember(true)) return;
      if (!mounted) return;
      if (!remember) input.clear();
    }
    final cancel = CancelToken();
    setState(() {
      token = cancel;
      status = widget.scan ? '正在解析音轨…' : '正在搜索…';
      results = [];
    });
    void progress(String label) {
      if (mounted && !cancel.isCancelled) setState(() => status = label);
    }

    try {
      if (!widget.scan) {
        final response = await dio.get(
          'https://lrclib.net/api/search',
          queryParameters: {
            'track_name': q,
            if (artist.text.trim().isNotEmpty)
              'artist_name': artist.text.trim(),
          },
          options: Options(
            headers: {'User-Agent': 'BiliZ/$versionName (Android)'},
          ),
          cancelToken: cancel,
        );
        if (!mounted) return;
        results = (response.data as List)
            .where((v) => body(v).isNotEmpty)
            .toList();
        progress(results.isEmpty ? '未找到歌词，试试精简歌名或去掉歌手名' : '点击结果预览歌词');
        return;
      }
      final uri = await widget.url();
      if (!mounted || cancel.isCancelled) return;
      final audio = await dio.getUri<ResponseBody>(
        uri,
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Referer': 'https://www.bilibili.com/',
            'User-Agent': 'Mozilla/5.0',
          },
        ),
        cancelToken: cancel,
      );
      final bytes = BytesBuilder(copy: false);
      final total =
          int.tryParse(audio.headers.value('content-length') ?? '') ?? 0;
      int shown = -1;
      await for (final chunk in audio.data!.stream) {
        if (bytes.length + chunk.length > 25000000 || total > 25000000) {
          throw const FormatException('音轨超过 25 MB，请改用联网或本地导入');
        }
        bytes.add(chunk);
        final pct = total > 0
            ? bytes.length * 100 ~/ total
            : bytes.length ~/ 1048576;
        if (pct != shown) {
          shown = pct;
          progress('正在读取音轨 $pct${total > 0 ? "%" : " MB"}');
        }
      }
      if (!mounted || cancel.isCancelled) return;
      if (bytes.isEmpty || total > 0 && bytes.length != total) {
        throw const FormatException('音轨读取不完整，请重试');
      }
      progress('正在上传音轨…');
      final res = await dio.post(
        'https://api.groq.com/openai/v1/audio/transcriptions',
        options: Options(
          followRedirects: false,
          headers: {'Authorization': 'Bearer $q'},
        ),
        data: FormData.fromMap({
          'model': 'whisper-large-v3-turbo',
          'response_format': 'verbose_json',
          'file': MultipartFile.fromBytes(
            bytes.takeBytes(),
            filename: 'audio.m4a',
          ),
        }),
        cancelToken: cancel,
        onSendProgress: (n, t) =>
            progress(n == t ? '正在识别人声并生成时间轴…' : '上传中 ${n * 100 ~/ t}%'),
      );
      if (mounted && !cancel.isCancelled) {
        Navigator.pop(context, Lyrics.segments(res.data['segments'] as List));
      }
    } on FormatException catch (e) {
      progress(e.message);
    } on DioException catch (e) {
      progress(switch (e.response?.statusCode) {
        401 => '密钥无效，请重新输入',
        429 => '请求过多或额度不足，请稍后重试',
        413 => '音频过大',
        400 => '服务无法解析请求或音轨',
        _ => '请求失败，请检查网络和服务可用性',
      });
    } catch (_) {
      progress('无法解析音轨或服务响应，请重试');
    } finally {
      if (mounted) setState(() => token = null);
    }
  }

  String body(dynamic v) {
    final synced = (v['syncedLyrics'] as String? ?? '').trim();
    return synced.isNotEmpty
        ? synced
        : (v['plainLyrics'] as String? ?? '').trim();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.scan ? '扫描导入' : '联网导入')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          if (widget.scan)
            const Text('Groq Whisper · 识别整首音频，最多 25 MB。歌声、伴奏可能影响准确率。')
          else
            const Text('LRCLIB · 可修改歌名，歌手选填'),
          TextField(
            controller: input,
            enabled: token == null && !keyBusy,
            onChanged: widget.scan && remember ? (_) => setState(() {}) : null,
            obscureText: widget.scan,
            autocorrect: widget.scan ? false : null,
            enableSuggestions: !widget.scan,
            decoration: InputDecoration(
              labelText: widget.scan ? 'Groq API Key' : '歌曲名称',
            ),
          ),
          if (widget.scan)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('记住 API Key'),
              subtitle: Text(
                remember && savedKey != null && input.text.trim() == savedKey
                    ? '已加密保存在本机，取消勾选即可删除'
                    : remember
                    ? '确认扫描时保存当前密钥'
                    : '仅本次使用，勾选后加密保存在本机',
              ),
              value: remember,
              onChanged: keyBusy || token != null
                  ? null
                  : (value) => _setRemember(value == true),
            )
          else
            TextField(
              controller: artist,
              enabled: token == null,
              decoration: const InputDecoration(labelText: '歌手（选填）'),
            ),
          if (widget.scan) ...[
            const SizedBox(height: 12),
            GroqCheckCard(
              dio: dio,
              input: input,
              enabled: token == null && !keyBusy,
            ),
          ],
          const SizedBox(height: 18),
          if (token == null)
            FilledButton(
              onPressed: keyBusy ? null : run,
              child: Text(widget.scan ? '开始扫描' : '搜索歌词'),
            )
          else ...[
            const LinearProgressIndicator(),
            TextButton(
              onPressed: () {
                token?.cancel();
                Navigator.pop(context);
              },
              child: const Text('停止并返回'),
            ),
          ],
          Text(status),
          for (final v in results)
            ListTile(
              title: Text(v['trackName'] ?? ''),
              subtitle: Text(
                '${v["artistName"]} · ${formatTime((v["duration"] as num?)?.round() ?? 0)} · ${v["syncedLyrics"] == null ? "纯文本" : "带时间轴"}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                try {
                  Navigator.pop(context, Lyrics.parse(body(v)));
                } catch (_) {
                  setState(() => status = '歌词格式无法解析');
                }
              },
            ),
        ],
      ),
    ),
  );
}

class LyricEditor extends StatefulWidget {
  const LyricEditor(
    this.data,
    this.player,
    this.item,
    this.importing,
    this.replace, {
    super.key,
  });
  final Lyrics data;
  final BiliPlayer player;
  final MediaItem item;
  final bool importing, replace;
  @override
  State<LyricEditor> createState() => _EditorState();
}

class _EditorState extends State<LyricEditor> {
  late final rows = List<Cue>.of(widget.data.lines);
  Future<void> line(int i, {bool add = false}) async {
    final c = add ? const Cue('') : rows[i];
    String body = c.text;
    final time = TextEditingController(
      text: c.start == null ? '' : stamp(c.start!),
    );
    String? error;
    final result = await showDialog<Cue>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) {
          void setTime(int n) {
            time.text = stamp(n < 0 ? 0 : n);
            update(() => error = null);
          }

          return AlertDialog(
            scrollable: true,
            title: Text(add ? '新增歌词' : '编辑第 ${i + 1} 行'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: time,
                  decoration: InputDecoration(
                    labelText: '分:秒.毫秒（可留空）',
                    errorText: error,
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final step in [-100, 100])
                      TextButton(
                        onPressed: () =>
                            setTime((parseStamp(time.text) ?? 0) + step),
                        child: Text(step < 0 ? '提前 0.1s' : '延后 0.1s'),
                      ),
                    TextButton(
                      onPressed: () {
                        if (widget.player.mediaItem.value?.id !=
                            widget.item.id) {
                          update(() => error = '已切歌，无法取当前时间');
                          return;
                        }
                        setTime(
                          widget.player.currentPosition.inMilliseconds -
                              widget.data.offset,
                        );
                      },
                      child: const Text('取当前时间'),
                    ),
                  ],
                ),
                TextFormField(
                  initialValue: body,
                  maxLines: null,
                  decoration: const InputDecoration(labelText: '歌词文字'),
                  onChanged: (s) => body = s,
                ),
              ],
            ),
            actions: [
              if (!add)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, const Cue('')),
                  child: const Text('删除'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  final start = parseStamp(time.text);
                  if (body.trim().isEmpty ||
                      time.text.trim().isNotEmpty && start == null) {
                    update(() => error = '请检查文字和时间格式');
                    return;
                  }
                  final end = start != null && c.start != null && c.end != null
                      ? start + c.end! - c.start!
                      : null;
                  Navigator.pop(ctx, Cue(body.trim(), start, end));
                },
                child: const Text('确定'),
              ),
            ],
          );
        },
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => time.dispose());
    if (!mounted || result == null) return;
    setState(() {
      if (add) {
        rows.insert(i, result);
      } else if (result.text.isEmpty) {
        rows.removeAt(i);
      } else {
        rows[i] = result;
      }
    });
  }

  Future<void> finish() async {
    if (widget.importing &&
        widget.replace &&
        !await confirm(
          context,
          '替换原有歌词？',
          '将替换「${widget.item.title}」的本地歌词和偏移。',
          '替换',
        )) {
      return;
    }
    if (!mounted) return;
    if (rows.every((c) => c.start != null)) {
      rows.sort((a, b) => a.start!.compareTo(b.start!));
    }
    Navigator.pop(context, Lyrics(rows, widget.data.offset));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.importing ? '歌词预览' : '编辑歌词'),
      actions: [
        TextButton(
          onPressed: rows.isEmpty ? null : finish,
          child: Text(widget.importing ? '确认导入' : '保存'),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          ListTile(
            title: Text(
              widget.item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${rows.length} 行 · ${rows.where((c) => c.start != null).length} 行带时间戳',
            ),
            trailing: IconButton(
              tooltip: '末尾新增',
              icon: const Icon(Icons.add),
              onPressed: () => line(rows.length, add: true),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final c = rows[i];
                return ListTile(
                  onTap: () => line(i),
                  leading: Text(
                    c.start == null ? '未打点' : stamp(c.start!),
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: Text(c.text, style: const TextStyle(fontSize: 14)),
                  trailing: IconButton(
                    tooltip: '下方插入',
                    onPressed: () => line(i + 1, add: true),
                    icon: const Icon(Icons.playlist_add),
                  ),
                );
              },
            ),
          ),
          StreamBuilder<MediaItem?>(
            stream: widget.player.mediaItem,
            initialData: widget.player.mediaItem.value,
            builder: (_, m) => m.data?.id != widget.item.id
                ? const ListTile(title: Text('已切歌，保存仍对应原音频'))
                : StreamBuilder<PlaybackState>(
                    stream: widget.player.playbackState,
                    initialData: widget.player.playbackState.value,
                    builder: (_, s) {
                      final playing = s.data?.playing ?? false;
                      return ListTile(
                        tileColor: Theme.of(
                          context,
                        ).colorScheme.primaryContainer,
                        title: StreamBuilder<Duration>(
                          stream: AudioService.position,
                          builder: (_, d) =>
                              Text(stamp(d.data?.inMilliseconds ?? 0)),
                        ),
                        subtitle: const Text('点行编辑 · 取当前时间打点'),
                        trailing: IconButton.filled(
                          onPressed: playing
                              ? widget.player.pause
                              : widget.player.play,
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}
