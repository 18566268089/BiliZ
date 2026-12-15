import 'app_settings.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'player.dart';

const _channel = MethodChannel('bili/media_status');

String diagnoseMedia(Map<String, dynamic> m, bool playing) {
  if (!playing) return '请先播放一首音频，听到声音后刷新。';
  if (m['service'] != true) return 'Android 媒体服务未连接，请返回播放页暂停后再播放。';
  if (m['publishError'] != null) return '系统拒绝发布或更新通知，请保持应用在前台，点「重新发布」。';
  if (m['nativePlaying'] != true || m['active'] != true) {
    return '媒体会话没有进入播放状态，请暂停后重新播放。';
  }
  if (m['channel'] == 0) return '音频播放渠道已关闭，请点「通知设置」开启该渠道。';
  if (m['cards'] == 0) {
    if (m['enabled'] == false || m['permission'] == false) {
      return '未查到播放卡片，普通通知也未开启。请尝试开启通知后重新发布。';
    }
    return '媒体会话已激活，系统没有返回播放通知。请先查看控制中心的媒体控件，仍未出现时点「重新发布」。';
  }
  if (m['token'] != true) return '播放通知缺少会话令牌，请点「重新发布」。';
  if (m['metadata'] != true && m['nativeMetadata'] != true) {
    return '系统未收到曲目信息，请切换曲目后刷新。';
  }
  if ((m['state'] ?? m['nativeState']) != 3) return '系统会话尚未显示播放中，请等音频开始后刷新。';
  return '系统已收到播放卡片并正在播放。请展开控制中心查看媒体控件，也可检查锁屏媒体显示设置。';
}

Future<void> showMediaStatus(BuildContext context, BiliPlayer player) async {
  bool twilight = false;
  Future<String> read({bool retry = false, bool? custom}) async {
    if (custom != null) {
      await _channel.invokeMethod<void>('twilight', custom);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    String? retryStatus;
    if (retry) {
      final ok = await _channel.invokeMethod<bool>('retry');
      retryStatus = ok == true ? '已请求重新发布' : '未能重新发布，请确认音频正在播放';
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    final m = await _channel.invokeMapMethod<String, dynamic>('read');
    if (m == null) return '未读取到系统状态';
    twilight = m['twilight'] == true;
    final state = player.playbackState.value;
    final importance = m['channel'];
    final channel = switch (importance) {
      null => '尚未创建',
      -1 => '系统不区分渠道',
      0 => '关闭',
      _ => '开启 ($importance)',
    };
    final session = switch (m['state'] ?? m['nativeState']) {
      null => '未读取到',
      2 => '暂停',
      3 => '播放中',
      6 || 8 => '加载中',
      _ => '${m["state"]}',
    };
    final hint = diagnoseMedia(m, state.playing);
    return [
      ?retryStatus,
      hint,
      '',
      'BiliZ $versionName · ${m["device"]}',
      '通知样式：${mediaLayoutLabel(m)}',
      if (m['template'] != null) '系统通知模板：${m["template"]}',
      if (m['customCard'] == true)
        '自定义视图：收起${m["customCompact"] == true ? "有" : "无"} · 展开${m["customExpanded"] == true ? "有" : "无"}',
      if (twilight && (m['enabled'] == false || m['permission'] == false))
        '开启通知权限后可使用樱花白，当前回退至系统模板。',
      '通知权限：${m["permission"] == true ? "已授权或无需申请" : "未授权"}',
      '媒体服务：${m["service"] == true ? "已连接" : "未连接"}',
      '原生会话：${m["active"] == true ? "已激活" : "未激活"} · 播放=${m["nativePlaying"]}',
      '前台发布：${m["published"] ?? 0} 次 · 补发 ${m["retries"] ?? 0} 次',
      '原生发布异常：${m["publishError"] ?? "未记录"}',
      '应用通知：${m["enabled"] == true ? "开启" : "关闭"}',
      '音频播放渠道：$channel',
      '系统播放通知：${m["cards"]} 张',
      '前台服务标记：${m["foreground"] == true ? "有" : "无"}',
      '卡片会话令牌：${m["token"] == true ? "有" : "未检出"}',
      '媒体会话：$session',
      '曲目信息：${m["metadata"] == true || m["nativeMetadata"] == true ? "有" : "未检出"}',
      '引擎：${player.engineStatus}',
      '上报：${state.processingState.name} / playing=${state.playing}',
      '最近服务异常：${player.lastServiceError ?? "未记录"}',
    ].join('\n');
  }

  var data = read();
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => FutureBuilder<String>(
        future: data,
        builder: (ctx, snapshot) {
          final report = snapshot.connectionState != ConnectionState.done
              ? null
              : snapshot.data ??
                    '无法读取 Android 媒体状态（${snapshot.error.runtimeType}）';
          return AlertDialog(
            title: const Text('通知栏播放器诊断'),
            content: SingleChildScrollView(
              child: SelectableText(report ?? '正在读取…'),
            ),
            actions: [
              TextButton(
                onPressed: report == null
                    ? null
                    : () => update(() {
                        data = read(custom: !twilight);
                      }),
                child: Text(twilight ? '使用系统单封面' : '使用樱花白 V4'),
              ),
              TextButton(
                onPressed: report == null
                    ? null
                    : () => update(() {
                        data = read(retry: true);
                      }),
                child: const Text('重新发布'),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    await _channel.invokeMethod<void>('settings');
                  } catch (_) {
                    if (ctx.mounted) {
                      update(() {
                        data = Future.value('请前往系统设置 → 应用 → BiliZ → 通知。');
                      });
                    }
                  }
                },
                child: const Text('通知设置'),
              ),
              TextButton(
                onPressed: () => update(() {
                  data = read();
                }),
                child: const Text('刷新'),
              ),
              TextButton(
                onPressed: report == null
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: report));
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('检查结果已复制')),
                          );
                        }
                      },
                child: const Text('复制结果'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

String mediaLayoutLabel(Map<dynamic, dynamic> m) {
  if (m['cards'] == 0) return '尚未发布';
  if (m['singleCover'] == true) {
    return m['hasCover'] == true ? '系统单封面' : '系统单封面（未检测到大图）';
  }
  if (m['systemCover'] == true) {
    return m['hasCover'] == true ? '樱花白 V4 · 系统封面' : '樱花白 V4（未检测到大图）';
  }
  return m['customCard'] == true ? '樱花白 V4' : '系统模板';
}
