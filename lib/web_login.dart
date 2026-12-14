import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'bili_api.dart';

class WebLogin extends StatefulWidget {
  const WebLogin({super.key, required this.api});
  final BiliApi api;
  @override
  State<WebLogin> createState() => _WebLoginState();
}

class _WebLoginState extends State<WebLogin> {
  Timer? _pollTimer;
  bool _checking = false;
  bool _finished = false;
  String? _lastAttempt;
  DateTime? _lastAttemptAt;
  String _status = '完成 B 站验证后将自动登录';

  bool get _active =>
      mounted && !_finished && ModalRoute.of(context)?.isCurrent == true;

  @override
  void initState() {
    super.initState();
    // Login may finish in the current page without a navigation or reload.
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_check());
    });
  }

  @override
  void dispose() {
    _finished = true;
    _pollTimer?.cancel();
    super.dispose();
  }

  void _setStatus(String status) {
    if (_active && _status != status) setState(() => _status = status);
  }

  Future<void> _check() async {
    if (_checking || !_active) return;
    _checking = true;
    try {
      final cookies = await CookieManager.instance().getCookies(
        url: WebUri('https://api.bilibili.com/'),
      );
      if (!_active) return;
      if (!cookies.any(
        (c) => c.name == 'SESSDATA' && c.value.trim().isNotEmpty,
      )) {
        _setStatus('完成 B 站验证后将自动登录');
        return;
      }
      // Compare a stable cookie header and avoid hammering the account API
      // if a stale cookie is present or verification temporarily fails.
      final pairs = cookies.map((c) => '${c.name}=${c.value}').toList()..sort();
      final session = pairs.join('; ');
      final now = DateTime.now();
      if (session == _lastAttempt &&
          _lastAttemptAt != null &&
          now.difference(_lastAttemptAt!) < const Duration(seconds: 5)) {
        return;
      }
      _lastAttempt = session;
      _lastAttemptAt = now;
      _setStatus('正在确认登录状态…');
      final accepted = await widget.api.acceptSession(
        session,
        isActive: () => _active,
      );
      if (accepted && mounted && _active) {
        _finished = true;
        _pollTimer?.cancel();
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      _setStatus('暂未确认登录，将自动重试');
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('B站官方网页登录')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(_status, textAlign: TextAlign.center),
        ),
        Expanded(
          child: InAppWebView(
            initialUrlRequest: URLRequest(
              url: WebUri(
                'https://passport.bilibili.com/h5-app/passport/login',
              ),
            ),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              useShouldOverrideUrlLoading: true,
            ),
            onLoadStop: (controller, url) => unawaited(_check()),
            onUpdateVisitedHistory: (controller, url, isReload) =>
                unawaited(_check()),
            shouldOverrideUrlLoading: (controller, action) async {
              final uri = action.request.url;
              if (uri == null) return NavigationActionPolicy.CANCEL;
              // Keep account input inside official Bilibili HTTPS pages.
              final allowed =
                  uri.scheme == 'https' &&
                  (uri.host == 'bilibili.com' ||
                      uri.host.endsWith('.bilibili.com'));
              return allowed
                  ? NavigationActionPolicy.ALLOW
                  : NavigationActionPolicy.CANCEL;
            },
          ),
        ),
      ],
    ),
  );
}
