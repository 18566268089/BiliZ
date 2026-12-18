# BiliZ 项目约定

本项目是 Android 优先的 B 站音视频播放器，支持播放列表、竖屏推荐与离线下载。使用中文沟通，引用项目相对路径和行号，验证结果以实际命令输出为准。

## 修改完成后自动递增版本并打包

除非用户另有指定，每次完成一批影响应用的修改（功能、修复、资源或构建配置）后，主动完成以下步骤，无需用户再次提醒。仅审查、讨论或只改文档和测试时无需发包。

1. 以 `pubspec.yaml` 的 `version` 为准，每批交付将补丁号和构建号各加 1，同步 `lib/app_settings.dart` 的 `versionName`（不含构建号）。核对 `dist/` 已有版本，避免覆盖历史包。同一批修改因验证失败重试时沿用本次版本。
2. 在项目根目录执行 `.\build-release.cmd`，默认生成签名 ARM64 Release APK。脚本会执行依赖解析、静态分析、Flutter 测试和构建。失败时定位并修复后重试，无法继续时明确报告阻塞原因，不能将旧包当作新包交付。
3. 用 Android SDK 的 `aapt2 dump badging` 核对新 APK 的 versionName、versionCode 和架构，确认 `dist/` 与 `dist/latest/` 的同名 APK 哈希一致。回复中提供版本号、APK 链接、验证结果及未完成的设备验收项。自动化测试不能代替真机验收。

## 工程入口

- 通知栏播放器只保留紧凑布局。系统可能自动选择展开区域，两个区域必须复用同一份紧凑视图。不要恢复独立展开布局、进度条或自定义展开箭头。

- 本地工具链为 Flutter 3.50.3、Dart 3.14.3、Android SDK 36，环境由 `scripts/env.ps1` 配置。
- `lib/` 为应用代码，`test/` 为回归测试，`platform-config/` 为 Android 原生配置及宿主源码，`scripts/` 为开发和构建脚本。
- 构建流程见 `scripts/build-apk.ps1`，环境准备与设备验收见 `README.md`。保留用户已有修改，不提交签名密钥或凭据。
