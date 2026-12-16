import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

typedef LocalHistoryEntry = ({Video video, int watchedAt});

/// Stores locally watched videos inside BiliZ, independent of Bilibili's cloud
/// history toggle.
class LocalHistoryStore extends ChangeNotifier {
  static const storageKey = 'local.history.v1';
  static const maxEntries = 100;

  final SharedPreferencesAsync prefs = SharedPreferencesAsync();
  final List<LocalHistoryEntry> _items = [];
  bool _loaded = false;

  List<LocalHistoryEntry> get items => List.unmodifiable(_items);

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw);
      if (data is! List) return;
      _items.clear();
      for (final row in data.whereType<Map>()) {
        final v = row['video'];
        final at = row['at'];
        if (v is Map && at is int) {
          _items.add((
            video: Video.fromJson(Map<String, dynamic>.from(v)),
            watchedAt: at,
          ));
        }
      }
      notifyListeners();
    } catch (_) {
      /* Ignore corrupted local history cache. */
    }
  }

  Future<void> record(Video video, {int? atMs}) async {
    if (video.bvid.isEmpty) return;
    await ensureLoaded();
    _items.removeWhere((e) => e.video.bvid == video.bvid);
    _items.insert(0, (
      video: video,
      watchedAt: atMs ?? DateTime.now().millisecondsSinceEpoch,
    ));
    if (_items.length > maxEntries) {
      _items.removeRange(maxEntries, _items.length);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> remove(String bvid) async {
    await ensureLoaded();
    final before = _items.length;
    _items.removeWhere((e) => e.video.bvid == bvid);
    if (_items.length == before) return;
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    await ensureLoaded();
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      await prefs.setString(
        storageKey,
        jsonEncode([
          for (final e in _items) {'video': e.video.toJson(), 'at': e.watchedAt},
        ]),
      );
    } catch (_) {
      /* Ignore storage write failures. */
    }
  }

  void resetForTest() {
    _items.clear();
    _loaded = false;
  }
}

final localHistory = LocalHistoryStore();
