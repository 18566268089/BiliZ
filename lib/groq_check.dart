import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

enum GroqStatus {
  idle('Groq 连接', '可不填密钥，检测不会上传音频。'),
  checking('正在连接 Groq…', '正在等待服务器响应…'),
  reachable('Groq 连接正常', '服务器已响应，未验证密钥。'),
  verified('Groq 连接正常', '服务器已响应，当前密钥验证通过。'),
  invalid('已连接，密钥无效', '请检查 API Key，更新后重新检测。'),
  denied('访问受限', '服务器拒绝访问，无法验证密钥。'),
  limited('请求过于频繁', '服务器已响应，请稍后再试。'),
  unavailable('Groq 服务异常', '服务器暂时不可用，请稍后重试。'),
  unexpected('响应异常', '未收到预期的接口响应，请检查网络。'),
  timeout('连接超时', '请检查网络连接，稍后重试。'),
  certificate('安全连接失败', '请检查系统时间和网络环境。'),
  offline('无法连接 Groq', '请检查网络连接，稍后重试。');

  const GroqStatus(this.title, this.description);
  final String title, description;
}

Future<GroqStatus> checkGroq(Dio dio, String input, CancelToken cancel) async {
  final key = input.trim();
  try {
    final response = await dio
        .get<String>(
          'https://api.groq.com/openai/v1/models',
          options: Options(
            headers: {if (key.isNotEmpty) 'Authorization': 'Bearer $key'},
            followRedirects: false,
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
          ),
          cancelToken: cancel,
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            cancel.cancel();
            throw TimeoutException('Groq');
          },
        );
    switch (response.statusCode ?? 0) {
      case 200:
        final data = jsonDecode(response.data ?? '');
        if (data is! Map || data['data'] is! List) return GroqStatus.unexpected;
        return key.isEmpty ? GroqStatus.reachable : GroqStatus.verified;
      case 401:
        // An unauthenticated request should reach the API and be rejected.
        return key.isEmpty ? GroqStatus.reachable : GroqStatus.invalid;
      case 403:
        return GroqStatus.denied;
      case 429:
        return GroqStatus.limited;
      case >= 500:
        return GroqStatus.unavailable;
      default:
        return GroqStatus.unexpected;
    }
  } on TimeoutException {
    return GroqStatus.timeout;
  } on FormatException {
    return GroqStatus.unexpected;
  } on DioException catch (e) {
    if (e.error is HandshakeException ||
        e.type == DioExceptionType.badCertificate) {
      return GroqStatus.certificate;
    }
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout => GroqStatus.timeout,
      _ => GroqStatus.offline,
    };
  } catch (_) {
    return GroqStatus.offline;
  }
}

class GroqCheckCard extends StatefulWidget {
  const GroqCheckCard({
    super.key,
    required this.dio,
    required this.input,
    required this.enabled,
  });
  final Dio dio;
  final TextEditingController input;
  final bool enabled;

  @override
  State<GroqCheckCard> createState() => _GroqCheckCardState();
}

class _GroqCheckCardState extends State<GroqCheckCard> {
  GroqStatus status = GroqStatus.idle;
  CancelToken? pending;
  String? checkedText;

  @override
  void initState() {
    super.initState();
    widget.input.addListener(_changed);
  }

  void _changed() {
    if (checkedText != null && checkedText != widget.input.text) {
      _reset();
      setState(() {});
    }
  }

  void _reset() {
    pending?.cancel();
    pending = null;
    checkedText = null;
    status = GroqStatus.idle;
  }

  @override
  void didUpdateWidget(GroqCheckCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.input != widget.input) {
      oldWidget.input.removeListener(_changed);
      widget.input.addListener(_changed);
      _reset();
    }
    if (!widget.enabled && pending != null) _reset();
  }

  @override
  void dispose() {
    widget.input.removeListener(_changed);
    _reset();
    super.dispose();
  }

  Future<void> _check() async {
    if (pending != null || !widget.enabled) return;
    FocusScope.of(context).unfocus();
    final cancel = pending = CancelToken();
    checkedText = widget.input.text;
    setState(() => status = GroqStatus.checking);
    final result = await checkGroq(widget.dio, widget.input.text, cancel);
    if (!mounted || pending != cancel) return;
    setState(() {
      pending = null;
      status = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final idle = status == GroqStatus.idle;
    final (color, background, icon) = switch (status) {
      GroqStatus.idle => (
        Theme.of(context).colorScheme.onSurface,
        Theme.of(context).colorScheme.surface,
        Icons.wifi_rounded,
      ),
      GroqStatus.checking => (
        const Color(0xff5364bc),
        const Color(0xfff0f3ff),
        Icons.sync,
      ),
      GroqStatus.verified || GroqStatus.reachable => (
        const Color(0xff10775e),
        const Color(0xffe9f8f2),
        Icons.check_circle_outline,
      ),
      GroqStatus.invalid || GroqStatus.limited || GroqStatus.denied => (
        const Color(0xff985918),
        const Color(0xfffff5e5),
        Icons.info_outline,
      ),
      _ => (
        const Color(0xffb83b44),
        const Color(0xfffff0ef),
        Icons.error_outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 10, 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: idle
              ? Theme.of(context).colorScheme.outlineVariant
              : background,
        ),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  if (pending != null)
                    SizedBox.square(
                      dimension: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  else
                    Icon(icon, color: color, size: 21),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                  if (pending == null)
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: idle
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Colors.white,
                        foregroundColor: idle
                            ? Theme.of(context).colorScheme.primary
                            : color,
                      ),
                      onPressed: widget.enabled ? _check : null,
                      child: Text(
                        idle
                            ? '检测连接'
                            : status == GroqStatus.timeout ||
                                  status == GroqStatus.offline
                            ? '重试'
                            : '重新检测',
                      ),
                    ),
                ],
              ),
            ),
            Text(
              status.description,
              style: TextStyle(
                color: idle
                    ? Theme.of(context).colorScheme.onSurfaceVariant
                    : color,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
