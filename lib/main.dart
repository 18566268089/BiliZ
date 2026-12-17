import 'app_settings.dart';
import 'download_manager.dart';
import 'portrait_profile.dart';
import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import 'bili_api.dart';
import 'home.dart';
import 'player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await settings.load();
  await portraitProfile.load();
  await downloadManager.ensureLoaded();
  final api = BiliApi();
  final player = await AudioService.init<BiliPlayer>(
    builder: () => BiliPlayer(api),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.bilivideo.audio.playback',
      androidNotificationChannelName: '音频播放',
      androidNotificationIcon: 'drawable/ic_stat_bili_audio',
      androidNotificationClickStartsActivity: true,
      androidShowNotificationBadge: false,
      notificationColor: Color(0xFFE94A83),
      artDownscaleWidth: 448,
      artDownscaleHeight: 252,
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  await player.configure();
  runApp(
    ListenableBuilder(
      listenable: settings,
      child: Home(api: api, player: player),
      builder: (_, home) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'BiliZ',
        theme: themes[settings.palette].build(false),
        darkTheme: themes[settings.palette].build(true),
        themeMode: settings.mode,
        home: home,
      ),
    ),
  );
}
