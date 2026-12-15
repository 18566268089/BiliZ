# BiliZ / BiliVideo

Android 优先的个人 B 站视频和音频播放器，使用 Flutter/Dart 和 Android Media3。

## Android v0.9.1

首页点「竖屏」从当前推荐开播，也可以从视频详情右上角进入竖屏。下滑看下一条，上滑看上一条。左滑进入作者主页，沿用当前播放进度。作者主页按发布时间从新到旧浏览公开投稿，右滑回到原推荐视频。若当前视频未列入该作者公开投稿，下滑从最新作品开始。

- 轻点画面切换控件，双击播放或暂停。播放时长按以 2 倍速播放，松开恢复。
- 竖屏星标编辑 B 站收藏夹，点确认后提交。列表加号仅写入本地播放列表，耳机切换到音频播放器。
- 简介正文默认折叠，点箭头展开或收起。作者栏的列表、耳机和简介箭头使用同款圆形按钮。热门评论下方可打开相关推荐，返回时保留浏览位置。
- 竖屏模式保留视频比例，横向素材完整显示。原横屏全屏入口仍在详情播放器底部。

## Android v0.8.0

- 视频下方可切换简介与评论。点时间戳跳到当前分 P 的对应进度，点回复数展开楼中楼。横屏点气泡打开右侧评论面板。
- 开始播放后点「弹」开启弹幕，点滑杆设置显示范围、不透明度、字号、速度、类型和屏蔽词。偏好保存在本机。点击弹幕输入框暂停播放，完成输入或关闭后恢复之前的播放状态。
- 发送弹幕、评论、回复和点赞需要有效的 B 站登录状态及相应权限。评论和弹幕加载失败可以独立重试。
- 进度条位于视频底边。安装时使用 dist/latest 目录下带版本号的 APK。

## Android v0.7.0

- 在「首页」下拉刷新或点「换一批」。个性化推荐不可用时会尝试加载「热门推荐」。点顶部搜索栏，可分批加载更多视频。
- 点推荐、搜索结果或收藏夹内的视频进入详情。点封面播放，可拖动进度、暂停、切换分 P、进出全屏。详情中的「加入播放列表」保存当前分 P，收藏列表右侧的添加按钮保留全部分 P 导入。
- 点「只听音频」进入原音频播放器，点作者旁的「返回视频」切回。切换会重新请求播放地址，沿用分 P、进度和暂停状态。视频切到后台会暂停，后台听歌请先切到纯音频。
- 视频模式需要账号可访问的 H.264 视频流与独立音轨，优先选择 720p。推荐、搜索和媒体地址取决于 B 站接口与账号权限。独立 HTML 预览仍展示原音频流程。
- 真机验收建议选择多分 P 视频，切到 P2，拖至 1:26 并暂停。切到音频后检查仍暂停于 P2 的 1:26，继续播放几秒后返回视频，检查进度、声音和画面，再检查锁屏音频控制。

## 手机界面与功能预览（无需安卓虚拟机）

双击 `start-preview.cmd` 或 `start-mobile.cmd`。脚本只需要本机已有的 Node.js，无需 Flutter、Android SDK、系统镜像或任何第三方依赖。它生成并打开 `preview/mobile-preview.html`，所有样式、逻辑和测试音频都在该 HTML 中，不需要启动本地服务器，终端关闭也可继续预览。已经生成的 HTML 可以直接双击打开，连 Node.js 都不需要。

需要通过本地 HTTP 调试时，可选用 `start-preview.cmd -Serve`，默认地址 `http://127.0.0.1:4178`；端口被占用时加 `-Port 4179`，保持终端打开，按 Ctrl+C 停止。当前执行环境对本机端口连接有限制，HTTP 浏览器联调尚未完成；推荐默认的独立 HTML 方式。

预览以手机尺寸显示，支持示例账号登录 / 退出、收藏夹与分组两级浏览、列表/双列网格切换、视频全部分 P 添加、去重、分组管理、多选 / 全选、批量移动与移除、播放 / 暂停、进度拖动、上下曲、随机及循环。播放列表、分组和排列偏好保存在当前浏览器。上方导航和下方播放器固定，只有列表区域滚动。点击顶部「通知栏预览」可查看模拟的系统媒体卡片，并操作同一测试播放器。

这是独立的交互原型，源码在 `preview/`，不是运行中的 Flutter APK。示例收藏不对应真实 B 站视频；音频是本机生成的低音量 12 秒测试音。预览不读取真实账号；通知栏仅为交互模拟，不产生真实 Android 通知，也不验证安卓锁屏、后台服务或 B 站接口。真实功能仍需在 Android 应用中验证。后续页面改动需要同步到 Flutter 界面。

无需安装任何依赖即可检查预览逻辑和本机服务器：

```powershell
node --test test/preview.test.mjs test/preview_layout_media.test.mjs
```

## 当前状态

0.4.0：实现 V5 网格/列表排列。在收藏夹/播放分组页和视频/音频内容页分别记忆布局，默认列表；网格保留多选、全选、播放及批量操作。使用已有 Android AudioService 媒体会话，新增通知栏专用图标、实际播放状态监听、标准播放/暂停/上下曲及可用时进度控制；播放时发布媒体状态，暂停保持会话，停止后清空媒体信息。通知卡片的显示由 Android/OEM 系统管理，尚待真机确认。相关独立业务测试：`test/layout_media_check.dart`。

0.3.0 源码：播放列表采用 V4 两级分组设计，固定入口为全部音频与未分组；支持新建、重命名、删除分组及单曲/批量移动。删除分组会把音频退回未分组。原 0.2.0 播放列表自动迁移，不删除原数据；新版将曲目、分组及归属关系一并存储在 `playlist_library_v1`。每首音频按 BVID 与 CID 唯一识别，播放队列按分组选择生成独立快照，整理分组不会打断播放。浏览器预览已同步分组流程。分组独立业务测试为 `test/playlist_library_check.dart`，使用 Dart SDK 直接运行。

这是待联调的首版源码，不是已经验证完成的 APK。Flutter、Android 36、Build-Tools 36.0.0、NDK 28.2.13676358 和 Dart 依赖已就绪，Android 原生宿主已生成，`flutter analyze` 已通过且无问题。后台音频配置冲突及 Flutter 3.50 的 Material UI 导入适配已修复。

历史调试 APK：`dist/BiliVideo-debug.apk`（176,601,134 字节，应用 ID `com.bilivideo.bili_audio`，版本 0.4.0 / versionCode 5）。2026-12-13 21:54 离线编译成功，`apksigner verify` 通过，与 0.3.0 签名证书一致，可覆盖安装。SHA-256：`A7C4FE47E934494A78E77969587EAAEF9697BB8D4D18B1F19FEF61FB22C2DC5A`。Flutter 静态分析无问题，布局、媒体状态、分组与批量独立 Dart 检查以及预览 7 项测试通过（含模拟 DOM 交互检查）。真实 Android 通知栏、账号与界面仍需真机验收；离线构建日志：`.tools/logs/apk-layout-media-offline.log`。

0.2.0 中收藏全选会逐页加载全部有效视频（可停止），批量导入按 BVID 和 CID 去重，将成功导入的曲目保存并保留失败/未处理的选择；播放列表批量移除需确认，仅修改本地列表。移除非当前曲目时保留当前播放标识并校正索引。`test/batch_logic_check.dart` 可用 Dart SDK 直接运行，无需安卓设备或网络；覆盖全分页（包含空页）、取消、重复分 P、部分失败和队列移除。

正式页面位于 `lib/home.dart`（收藏与列表）、`lib/player_widgets.dart`（迷你和完整播放器）、`lib/ui_components.dart`（通用视觉组件），批量逻辑位于 `lib/batch_logic.dart`。构建日志见 `.tools/logs/apk-ui-v3-offline.log`。之前的独立网页交互原型是设计预览，非正式应用运行时。

调试环境离线构建：当依赖缓存完整但 Gradle daemon 回环连接受限时，可用已下载的 Gradle 发行版启动 `assembleDebug --offline --no-daemon`，并让 `JAVA_OPTS` 与 `-Dorg.gradle.jvmargs` 匹配（如 `-Xmx4G -Xms64m -XX:MaxMetaspaceSize=2G -Dfile.encoding=UTF-8 -Duser.country=CN -Duser.language=zh -Duser.variant=`），指定 `-Ptarget-platform=android-arm,android-arm64,android-x64` 和 `-Ptarget=lib/main.dart`。先由 Flutter 工具生成当前版本的 `android/local.properties`。在本项目该方式已实际成功编译 0.1.1；构建日志见 `.tools/logs/apk-autologin-offline.log`。

`build-apk r6` 对全部 Android 原生插件做预检，并通过项目内 `flutter_inappwebview_android` 1.1.3 补丁修复 AGP 9 移除的 ProGuard 默认配置；WebView 编译平台与现有 Android 36 对齐。JNI 使用 CMake 3.22.1，其他依赖使用 Android 平台 35，缺失工具自动安装。末次构建的 Android Lint JAR 下载连接中断，Flutter 自动重试后成功。完整编译输出见 `.tools/logs/apk-build-latest.log`。

已编写的路径：

- 官方网页登录（适合同一台手机）及扫码登录；凭据交由设备安全存储保管。
- 读取账号创建的收藏夹、分页加载其中的视频；暂不包含订阅的他人收藏夹。
- 将视频的全部分 P 加入一个本地播放列表、去重、删除、重新启动后恢复列表。
- 解析独立音轨，播放、暂停、拖动、上一首、下一首、顺序 / 随机 / 循环播放。
- Android 前台媒体服务、通知栏和锁屏控制代码及配置。
- 每次切歌重新解析地址；播放失败允许点击播放重试。暂不支持网络中断后的自动恢复。

首版不包含多播放列表管理、云同步、离线下载、Windows 宿主或 Windows 媒体控制。

## Windows 开发和安卓模拟器

### 仅打包 APK：不需要安卓模拟器

优先运行 `setup-build.cmd`，然后运行 `build-apk.cmd`。前者只准备 Android 编译工具，不安装模拟器或系统镜像。`setup-build.cmd -Check` 可以只查看缺少的工具。

编译工具逐项安装并检查文件，已完成的软件包直接跳过。连接中断时，每个缺失软件包默认重试 3 次，间隔 3 秒；也可运行 `setup-build.cmd -Attempts 5`。失败后再次运行会保留已安装的工具，但 Android CLI 是否续传某个未下载完的归档由该工具决定，脚本不承诺字节级断点续传。

本机共享 JDK 21 可以直接复用。共享 Android SDK 具备 Android 36 / Build-Tools 36.0.0 时也会复用；缺少时默认使用本项目 `.tools/android-sdk`，把新增软件包安装在项目内。可用 `BILIVIDEO_ANDROID_SDK` 指定 SDK 路径。其他项目的源码和 Gradle 配置不会被修改。

当前安装的 Flutter 3.50.3 模板使用 Gradle 9.5.0、AGP 9.3.1、Android 36 和 NDK 28.2.13676358。它的最低版本检查要求 Gradle 9.3.1 和 AGP 9.1.1，因此不能直接套用 BookReader 的 Gradle 8.11.1 / AGP 8.9.1。Flutter 项目自己的 Gradle wrapper 负责下载所需 Gradle；不要通过忽略版本检查来强行套用旧版本。

打包脚本会先生成本项目 Android 宿主、解析依赖、静态检查、测试，再编译调试 APK。脚本从 APK 读取 versionName，输出到 `dist/latest/BiliZ-v<版本号>-debug.apk`，例如 `dist/latest/BiliZ-v0.9.2-debug.apk`。同版本重新打包会覆盖同名文件，其他版本保留。

针对 Maven Central 直连 TLS 握手中断，`build-apk r4` 默认把 Maven Central、Google 和 Gradle Plugin Portal 的 Maven 仓库地址映射到阿里云对应 HTTPS 镜像。映射同时覆盖插件仓库、Flutter included build 的依赖仓库、项目及 buildscript 仓库，POM 和 JAR 从同一镜像解析。Flutter 引擎仓库等其他地址不改动。证书验证保持启用，不降低 TLS 版本，也不删除已有缓存。

需要使用原始官方仓库时运行 `build-apk.cmd -Repositories official`；默认镜像模式等同 `build-apk.cmd -Repositories aliyun`。镜像可能存在同步延迟，如提示某个新版本不存在，可使用官方模式加上可用的 HTTP 代理。阿里云仓库说明：https://help.aliyun.com/zh/document_detail/436767.html 。

Gradle 网络：打包脚本会读取 `BILIVIDEO_PROXY`、`HTTPS_PROXY` / `HTTP_PROXY`，或 Windows 已启用的 HTTP 系统代理，转换为 Java / Gradle 使用的代理参数；只作用于当前构建进程，不改系统设置。支持不需要账号密码的 HTTP / Mixed 代理。使用 PAC 自动代理时，请显式设置本机 HTTP 代理端口，例如 `$env:BILIVIDEO_PROXY = 'http://127.0.0.1:7890'`（端口应与自己的代理软件一致）。`BILIVIDEO_PROXY=direct` 可禁用自动检测。

Flutter 的 Gradle 工程属于独立的 included build，应用 `android/settings.gradle.kts` 的插件仓库不会自动作用于它。`platform-config/gradle-repositories.init.gradle` 由构建脚本复制到本项目 Gradle 缓存的 `init.d` 下，为包括 Flutter 工具工程在内的插件解析补充官方 Maven Central、Google 仓库及 Gradle Plugin Portal，不修改 Flutter SDK。此配置不保证网络本身可达；插件下载失败时先核对构建输出的 `Build network` 行。

### 可选：完整安卓虚拟设备

在本目录打开 PowerShell。先检查环境（不会下载或安装）：

```powershell
.\setup-android.cmd -Check
```

准备工具和虚拟设备：

```powershell
.\setup-android.cmd
```

下载清单的正确路径是 `https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json`。如果本机无法访问 Google 存储，可以在当前 PowerShell 设置 Flutter 文档列出的社区镜像，再运行准备脚本；后续调试也从这个 PowerShell 启动，以继承这些设置：

```powershell
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
.\setup-android.cmd
```

该命令下载官方 Flutter stable，并校验官方 SHA-256；从现有 Android SDK 复制 command-line tools，安装本项目独立使用的 Android SDK / Emulator / API 35 Google APIs x86_64 镜像，创建 `BiliVideo_API35`。依赖、SDK、AVD、Gradle 缓存均放在项目 `.tools` 下，不迁移其他项目的工具。首次需下载数 GB 文件，并在终端审阅 Android SDK 许可。Flutter 版本记录在 `.tools/flutter-release.json`；生成的 `pubspec.lock` 应保留以复现依赖。

已有 JDK 默认使用 `JAVA_HOME` 或 `%LOCALAPPDATA%\AndroidTools\jdk-21`。command-line tools 默认从 `%LOCALAPPDATA%\AndroidTools\android-sdk` 或 `%LOCALAPPDATA%\Android\Sdk` 查找。

需要覆盖路径时，只在当前 PowerShell 会话设置：

```powershell
$env:BILIVIDEO_JAVA_HOME = 'C:\path\to\jdk-21'
$env:BILIVIDEO_FLUTTER_HOME = 'C:\path\to\flutter'
$env:BILIVIDEO_SEED_SDK = 'C:\path\to\existing\android-sdk'
# 可选：指定本项目专用 SDK。setup 会向该目录安装软件包。
$env:BILIVIDEO_ANDROID_SDK = 'D:\path\to\project-sdk'
```

启动可见模拟器并运行 App：

```powershell
.\start-android.cmd
```

Flutter 运行终端中 `r` 热重载，`R` 热重启，`q` 退出。模拟器保持运行，可在调试完成后手动关闭。

仅启动模拟器 / 列出虚拟设备 / 后台无窗口启动：

```powershell
.\start-emulator.cmd
.\start-emulator.cmd -List
.\start-emulator.cmd -Headless
```

连接安卓真机、开启开发者选项及 USB 调试后，可以绕过模拟器：

```powershell
.\.tools\android-sdk\platform-tools\adb.exe devices
.\start-android.cmd -Device 你的设备序列号
```

模拟器需要 BIOS 启用 CPU 虚拟化，并准备 Windows Hypervisor Platform 等兼容的加速支持。启动失败日志在 `.tools/logs/`；脚本等待开机有超时，不无限阻塞。默认端口 5554 被其他模拟器占用时可用 `-Port 5556`。

构建调试 APK：

```powershell
.\build-apk.cmd
```

带版本号的调试 APK 位于 `dist/`，原始产物位于 `build/app/outputs/flutter-apk/app-debug.apk`。只打包时先运行 `setup-build.cmd` 即可。调试 APK 使用调试签名。

## 验证

不下载工具的检查：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/verify-local.ps1
```

setup 生成 Android 原生宿主后会执行 `flutter pub get`、`flutter analyze`、`flutter test`。它在临时目录生成宿主再复制，不覆盖 `lib` 中的业务代码。`platform-config` 是 Android Manifest 和网络安全配置的源文件。

新版 Android command-line tools 附带 `android.exe` 时，准备脚本直接调用 `android sdk install`，使用 `platforms/android-36` 等路径；旧版工具继续使用 `sdkmanager.bat`。Windows 批处理参数统一显式引用，避免分号分隔的镜像 ID 被拆开。安装后检查平台、构建工具及完整系统镜像文件，缺包时停止，不继续创建 AVD。重新运行准备脚本会复用已安装的 Flutter 和 SDK 软件包。

安装脚本的离线回归检查（不下载 SDK）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-native-arguments.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/test-android-packages.ps1
```

必须完成的设备验收：

1. 官方页面同机登录；取消登录、扫码过期、退出及重新登录。
2. 私密收藏夹、空收藏夹、超过 20 项的收藏夹、失效视频。
3. 多分 P 视频添加、重复添加、重启保留、删除当前播放项。
4. 播放、拖动、自动下一首、随机与循环；断网提示及重新播放。
5. 锁屏至少 10 分钟、切后台、通知栏 / 锁屏 / 耳机控制，以及音频焦点变化。

代码不记录 Cookie，也不将凭据发送给自建服务器。应用自己的登录状态与 B 站 App / 桌面浏览器分开。B 站接口及官方登录页面可能调整，真实可用性必须以设备实测为准；没有权限或已失效的视频无法播放。仅为本机播放保存标识和元数据，不持久保存音频直链。

## 文件布局

- `lib/bili_api.dart`：登录会话、收藏和音轨接口、WBI 签名。
- `lib/player.dart`：媒体服务、队列和播放控制。
- `lib/main.dart`：收藏、播放列表和扫码登录界面。
- `lib/web_login.dart`：B站官方网页登录。
- `scripts/`：环境准备、宿主生成、模拟器启动、调试和编译。
- `test/`：WBI 固定输入回归测试。

参考：

- https://docs.flutter.dev/platform-integration/android/setup
- https://pub.dev/packages/audio_service
- https://pub.dev/packages/just_audio
- https://inappwebview.dev/docs/cookie-manager/
- https://github.com/yt-dlp/yt-dlp/blob/master/yt_dlp/extractor/bilibili.py
