import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

typedef SavedVideoProgress = ({int cid, int ms});

/// Persists recent video playback positions (bvid -> cid + ms) locally.
class VideoProgressStore {
  static const storageKey = 'video.progress.v1';
  static const maxEntries = 50;

  final SharedPreferencesAsync prefs = SharedPreferencesAsync();
  final Map<String, SavedVideoProgress> _entries = {};
  bool _loaded = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw);
      if (data is! Map) return;
      for (final entry in data.entries) {
        final v = entry.value;
        if (entry.key is String && v is Map) {
          final cid = v['cid'];
          final ms = v['ms'];
          if (cid is int && ms is int && ms > 0) {
            _entries[entry.key as String] = (cid: cid, ms: ms);
          }
        }
      }
    } catch (_) {
      /* Ignore corrupted progress cache. */
    }
  }

  Future<SavedVideoProgress?> read(String bvid) async {
    await ensureLoaded();
    return _entries[bvid];
  }

  /// Saves progress when watched > 5s and not near the end; clears near end.
  Future<void> save(
    String bvid, {
    required int cid,
    required int ms,
    required int durationMs,
  }) async {
    if (bvid.isEmpty || cid <= 0) return;
    await ensureLoaded();
    final nearEnd = durationMs > 0 && durationMs - ms <= 5000;
    if (ms < 5000 || nearEnd) {
      if (_entries.remove(bvid) != null) {
        await _persist();
      }
      return;
    }
    _entries.remove(bvid);
    _entries[bvid] = (cid: cid, ms: ms);
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    await _persist();
  }

  Future<void> _persist() async {
    try {
      await prefs.setString(
        storageKey,
        jsonEncode({
          for (final e in _entries.entries)
            e.key: {'cid': e.value.cid, 'ms': e.value.ms},
        }),
      );
    } catch (_) {
      /* Ignore storage write failures. */
    }
  }

  void resetForTest() {
    _entries.clear();
    _loaded = false;
  }
}

final videoProgress = VideoProgressStore();
