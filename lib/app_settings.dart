import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const versionName = '0.9.40';

enum NotificationPrivacy { off, always, smart }

class AppSettings extends ChangeNotifier {
  int palette = 0;
  ThemeMode mode = ThemeMode.system;
  bool remember = true,
      unplug = true,
      autoplay = false,
      syncHistory = false,
      backgroundPlay = false;
  NotificationPrivacy privacy = NotificationPrivacy.off;
  final privateQueues = <String>{};
  bool hidesQueue(String id) =>
      privacy == NotificationPrivacy.always ||
      (privacy == NotificationPrivacy.smart && privateQueues.contains(id));

  int lyricSize = 1;
  int videoQuality = 64;
  static const qualities = [(32, '480P'), (64, '720P'), (80, '1080P')];
  static String qualityLabel(int qn) =>
      qualities.firstWhere((e) => e.$1 == qn, orElse: () => qualities[1]).$2;
  static const sizes = ['小', '标准', '大', '特大'];
  static const modes = ['跟随系统', '浅色', '深色'];
  static const key = 'settings.v1';
  final prefs = SharedPreferencesAsync();
  Future<void> load() async {
    try {
      final data = jsonDecode(await prefs.getString(key) ?? '{}') as Map;
      palette = (data['palette'] as int? ?? 0).clamp(0, themes.length - 1);
      mode = ThemeMode.values[(data['mode'] as int? ?? 0).clamp(0, 2)];
      privacy =
          NotificationPrivacy.values
              .where((mode) => mode.name == data['privacy'])
              .firstOrNull ??
          NotificationPrivacy.off;
      privateQueues
        ..clear()
        ..addAll((data['privateQueues'] as List? ?? []).whereType<String>());
      remember = data['remember'] != false;
      unplug = data['unplug'] != false;
      autoplay = data['autoplay'] == true;
      syncHistory = data['syncHistory'] == true;
      backgroundPlay = data['backgroundPlay'] == true;
      lyricSize = (data['size'] as int? ?? 1).clamp(0, 3);
      final qn = data['quality'] as int? ?? 64;
      videoQuality = qualities.any((e) => e.$1 == qn) ? qn : 64;
    } catch (_) {
      /* Keep defaults if preferences are unavailable. */
    }
  }

  Future<void> save() async {
    notifyListeners();
    await prefs.setString(
      key,
      jsonEncode({
        'palette': palette,
        'mode': mode.index,
        'privacy': privacy.name,
        'privateQueues': privateQueues.toList(),
        'remember': remember,
        'unplug': unplug,
        'autoplay': autoplay,
        'syncHistory': syncHistory,
        'backgroundPlay': backgroundPlay,
        'size': lyricSize,
        'quality': videoQuality,
      }),
    );
    if (!remember) await prefs.remove('resume.v1');
  }
}

final settings = AppSettings();

class AppPalette {
  const AppPalette(
    this.name,
    this.light,
    this.dark,
    this.paper,
    this.soft,
    this.ink,
    this.night,
  );
  final String name;
  final Color light, dark, paper, soft, ink, night;
  ThemeData build(bool dim) {
    final bg = dim ? night : paper;
    final accent = dim ? dark : light;
    final text = dim ? const Color(0xfff6f7fc) : ink;
    final card = dim ? Color.lerp(bg, text, .065)! : Colors.white;
    final tint = dim ? Color.lerp(bg, accent, .19)! : soft;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: dim ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: accent,
          onPrimary: dim ? bg : Colors.white,
          primaryContainer: tint,
          onPrimaryContainer: accent,
          secondary: accent,
          secondaryContainer: tint,
          onSecondaryContainer: accent,
          surface: card,
          onSurface: text,
          onSurfaceVariant: Color.lerp(text, bg, .34),
          outlineVariant: Color.lerp(bg, text, .14),
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      cardColor: card,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: card),
      dividerColor: scheme.outlineVariant,
    );
  }
}

const themes = [
  AppPalette(
    '樱花粉',
    Color(0xffD44079),
    Color(0xffFF83AB),
    Color(0xffFFF6F9),
    Color(0xffFFE2ED),
    Color(0xff311E30),
    Color(0xff1E161E),
  ),
  AppPalette(
    '海盐蓝',
    Color(0xff2169CF),
    Color(0xff75B6FF),
    Color(0xffF3F8FF),
    Color(0xffDCEBFF),
    Color(0xff142C4D),
    Color(0xff101B2D),
  ),
  AppPalette(
    '薄荷绿',
    Color(0xff007E6D),
    Color(0xff52DEC1),
    Color(0xffF1FAF7),
    Color(0xffCCF2E7),
    Color(0xff123A35),
    Color(0xff0D211F),
  ),
  AppPalette(
    '暮山紫',
    Color(0xff7852C7),
    Color(0xffBD9DFF),
    Color(0xffF8F5FF),
    Color(0xffEBE2FF),
    Color(0xff30234C),
    Color(0xff1B172B),
  ),
  AppPalette(
    '落日橙',
    Color(0xffC44D20),
    Color(0xffFF975E),
    Color(0xffFFF7F0),
    Color(0xffFFE3CF),
    Color(0xff48291E),
    Color(0xff271A16),
  ),
  AppPalette(
    '柚子黄',
    Color(0xffA26700),
    Color(0xffFFD356),
    Color(0xffFFFAE9),
    Color(0xffFFEBA3),
    Color(0xff3C301D),
    Color(0xff211D14),
  ),
  AppPalette(
    '松林青',
    Color(0xff427442),
    Color(0xffA4D58A),
    Color(0xffF5F9F1),
    Color(0xffE0EED4),
    Color(0xff223523),
    Color(0xff152116),
  ),
  AppPalette(
    '莓果红',
    Color(0xffB72A48),
    Color(0xffFF7385),
    Color(0xffFFF5F4),
    Color(0xffFFDCDD),
    Color(0xff481C29),
    Color(0xff27141D),
  ),
  AppPalette(
    '极光靛',
    Color(0xff414BC9),
    Color(0xff919BFF),
    Color(0xffF5F6FF),
    Color(0xffE1E5FF),
    Color(0xff20234D),
    Color(0xff10132C),
  ),
  AppPalette(
    '雾岩灰',
    Color(0xff414951),
    Color(0xffE1E5E8),
    Color(0xffF5F6F6),
    Color(0xffE1E5E7),
    Color(0xff1E2429),
    Color(0xff141719),
  ),
];
