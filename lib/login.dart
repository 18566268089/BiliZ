import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'bili_api.dart';
import 'web_login.dart';

class Login extends StatefulWidget {
  const Login({super.key, required this.api});
  final BiliApi api;
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  String? url;
  String message = '正在生成二维码…';
  int generation = 0;
  @override
  void initState() {
    super.initState();
    unawaited(refresh());
  }

  @override
  void dispose() {
    generation++;
    super.dispose();
  }

  Future<void> refresh() async {
    final token = ++generation;
    setState(() {
      url = null;
      message = '正在生成二维码…';
    });
    try {
      final qr = await widget.api.createQr();
      if (!mounted || generation != token) return;
      setState(() {
        url = qr['url'] as String;
        message = '请用B站App扫描二维码并确认登录';
      });
      while (mounted && generation == token) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted || generation != token) return;
        final code = await widget.api.pollQr(qr['qrcode_key'] as String);
        if (!mounted || generation != token) return;
        if (code == 0) {
          Navigator.of(context).pop(true);
          return;
        }
        if (code == 86038) {
          setState(() {
            message = '二维码已过期，请刷新';
            url = null;
          });
          return;
        }
        setState(() {
          message = code == 86090 ? '已扫描，请在B站App确认登录' : '等待B站App扫码';
        });
      }
    } catch (_) {
      if (mounted && generation == token) {
        setState(() {
          message = '登录失败，请检查网络后刷新';
          url = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('登录B站')),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (url != null)
              ColoredBox(
                color: Colors.white,
                child: QrImageView(data: url!, size: 240),
              ),
            const SizedBox(height: 20),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            const Text(
              '扫码需要另一台设备上的B站App；\n同一台手机请使用下方网页登录。',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            OutlinedButton(onPressed: refresh, child: const Text('刷新二维码')),
            TextButton(
              onPressed: () async {
                generation++; // Stop QR polling while the official login page is open.
                final ok = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => WebLogin(api: widget.api)),
                );
                if (!context.mounted) return;
                if (ok == true) {
                  Navigator.of(context).pop(true);
                } else {
                  await refresh();
                }
              },
              child: const Text('在本机网页登录'),
            ),
          ],
        ),
      ),
    ),
  );
}
