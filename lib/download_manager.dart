import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'bili_api.dart';
import 'models.dart';

enum DownloadStatus { queued, downloading, paused, completed, failed, canceled }

class DownloadEntry {
  DownloadEntry({
    required this.id,
    required this.video,
    required this.audioOnly,
    required this.quality,
    required this.status,
    required this.createdAt,
    this.videoPath,
    this.audioPath,
    this.totalBytes = 0,
    this.receivedBytes = 0,
    this.speedBytesPerSec = 0,
    this.error,
  });

  final String id;
  final Video video;
  final bool audioOnly;
  final int quality;
  DownloadStatus status;
  final int createdAt;
  String? videoPath;
  String? audioPath;
  int totalBytes;
  int receivedBytes;
  double speedBytesPerSec;
  String? error;

  double get progress =>
      totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;

  String get badgeLabel =>
      audioOnly ? '纯音频' : '视频${AppSettings.qualityLabel(quality)}';

  Map<String, dynamic> toJson() => {
    'id': id,
    'video': video.toJson(),
    'audioOnly': audioOnly,
    'quality': quality,
    'status': status.name,
    'createdAt': createdAt,
    'videoPath': videoPath,
    'audioPath': audioPath,
    'totalBytes': totalBytes,
    'receivedBytes': receivedBytes,
  };

  factory DownloadEntry.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status'] as String? ?? 'failed';
    var status = DownloadStatus.values.firstWhere(
      (s) => s.name == rawStatus,
      orElse: () => DownloadStatus.failed,
    );
    // Interrupted downloads from a previous session become paused so user can resume.
    if (status == DownloadStatus.downloading ||
        status == DownloadStatus.queued) {
      status = DownloadStatus.paused;
    }
    return DownloadEntry(
      id: json['id'] as String,
      video: Video.fromJson(Map<String, dynamic>.from(json['video'] as Map)),
      audioOnly: json['audioOnly'] == true,
      quality: json['quality'] as int? ?? 64,
      status: status,
      createdAt: json['createdAt'] as int? ?? 0,
      videoPath: json['videoPath'] as String?,
      audioPath: json['audioPath'] as String?,
      totalBytes: json['totalBytes'] as int? ?? 0,
      receivedBytes: json['receivedBytes'] as int? ?? 0,
    );
  }
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Manages offline video (dual-track DASH) and audio-only downloads.
class DownloadManager extends ChangeNotifier {
  static const storageKey = 'downloads.v1';
  static const _channel = MethodChannel('bili/downloads');
  static const maxConcurrent = 2;

  final SharedPreferencesAsync prefs = SharedPreferencesAsync();
  final Dio _dio;
  DownloadManager({Dio? client})
    : _dio =
          client ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(minutes: 10),
              headers: const {
                'Referer': 'https://www.bilibili.com/',
                'User-Agent': 'Mozilla/5.0',
              },
            ),
          );

  final List<DownloadEntry> _entries = [];
  final Map<String, CancelToken> _tokens = {};
  final Set<String> _pausing = {};
  final Set<String> _running = {};
  final List<({BiliApi api, DownloadEntry entry})> _queue = [];
  bool _loaded = false;
  String? _baseDir;

  List<DownloadEntry> get entries => List.unmodifiable(_entries);

  List<DownloadEntry> get completed =>
      _entries.where((e) => e.status == DownloadStatus.completed).toList();

  List<DownloadEntry> get active => _entries
      .where(
        (e) =>
            e.status == DownloadStatus.downloading ||
            e.status == DownloadStatus.queued ||
            e.status == DownloadStatus.paused ||
            e.status == DownloadStatus.failed,
      )
      .toList();

  int get runningCount => _running.length;
  int get queuedCount => _queue.length;

  int get totalCompletedBytes => completed.fold(
    0,
    (sum, e) => sum + (e.totalBytes > 0 ? e.totalBytes : e.receivedBytes),
  );

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      _entries
        ..clear()
        ..addAll(
          list.whereType<Map>().map(
            (m) => DownloadEntry.fromJson(Map<String, dynamic>.from(m)),
          ),
        );
      notifyListeners();
    } catch (_) {
      /* Ignore corrupted download registry. */
    }
  }

  Future<String> _resolveBaseDir() async {
    if (_baseDir != null) return _baseDir!;
    try {
      final path = await _channel.invokeMethod<String>('dir');
      if (path != null && path.isNotEmpty) {
        _baseDir = path;
        return path;
      }
    } catch (_) {
      /* Fallback for desktop / test environments. */
    }
    final fallback = Directory('${Directory.systemTemp.path}/biliz-downloads');
    await fallback.create(recursive: true);
    _baseDir = fallback.path;
    return fallback.path;
  }

  StreamPair? findVideoPair(String videoKey, {String? downloadId}) {
    StreamPair? fallback;
    for (final e in _entries) {
      if (downloadId != null && e.id != downloadId) continue;
      if (e.status == DownloadStatus.completed &&
          !e.audioOnly &&
          e.video.key == videoKey &&
          e.videoPath != null &&
          e.audioPath != null &&
          File(e.videoPath!).existsSync() &&
          File(e.audioPath!).existsSync()) {
        final pair = (
          video: Uri.file(e.videoPath!),
          audio: Uri.file(e.audioPath!),
        );
        if (downloadId != null || e.quality == settings.videoQuality) {
          return pair;
        }
        fallback ??= pair;
      }
    }
    return fallback;
  }

  String? findAudioPath(String videoKey) {
    for (final e in _entries) {
      if (e.status == DownloadStatus.completed &&
          e.video.key == videoKey &&
          e.audioPath != null &&
          File(e.audioPath!).existsSync()) {
        return e.audioPath;
      }
    }
    return null;
  }

  Future<DownloadEntry> enqueue(
    BiliApi api,
    Video video, {
    required bool audioOnly,
    int? quality,
  }) async {
    await ensureLoaded();
    final qn = quality ?? settings.videoQuality;
    var target = video;
    if (target.cid == null) {
      final info = await api.detail(target);
      target = info.parts.first;
    }
    final id = '${target.bvid}_${target.cid}_${audioOnly ? 'a' : 'v$qn'}';
    final existing = _entries.where((e) => e.id == id).firstOrNull;
    if (existing != null &&
        (existing.status == DownloadStatus.completed ||
            existing.status == DownloadStatus.downloading ||
            existing.status == DownloadStatus.queued)) {
      return existing;
    }
    if (existing != null &&
        (existing.status == DownloadStatus.paused ||
            existing.status == DownloadStatus.failed)) {
      await resume(api, existing.id);
      return existing;
    }
    _entries.removeWhere((e) => e.id == id);
    final entry = DownloadEntry(
      id: id,
      video: target,
      audioOnly: audioOnly,
      quality: qn,
      status: DownloadStatus.queued,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _entries.insert(0, entry);
    _queue.add((api: api, entry: entry));
    notifyListeners();
    await _persist();
    _pumpQueue();
    return entry;
  }

  void _pumpQueue() {
    while (_running.length < maxConcurrent && _queue.isNotEmpty) {
      final job = _queue.removeAt(0);
      if (job.entry.status != DownloadStatus.queued) continue;
      _running.add(job.entry.id);
      unawaited(_runDownload(job.api, job.entry));
    }
  }

  Future<void> pause(String id) async {
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    if (entry.status == DownloadStatus.queued) {
      _queue.removeWhere((j) => j.entry.id == id);
      entry.status = DownloadStatus.paused;
      entry.speedBytesPerSec = 0;
      notifyListeners();
      await _persist();
      return;
    }
    if (entry.status == DownloadStatus.downloading) {
      _pausing.add(id);
      _tokens[id]?.cancel('pause');
    }
  }

  Future<void> resume(BiliApi api, String id) async {
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    if (entry.status != DownloadStatus.paused &&
        entry.status != DownloadStatus.failed) {
      return;
    }
    entry.status = DownloadStatus.queued;
    entry.error = null;
    entry.speedBytesPerSec = 0;
    _queue.removeWhere((j) => j.entry.id == id);
    _queue.add((api: api, entry: entry));
    notifyListeners();
    await _persist();
    _pumpQueue();
  }

  Future<void> _runDownload(BiliApi api, DownloadEntry entry) async {
    final token = CancelToken();
    _tokens[entry.id] = token;
    entry.status = DownloadStatus.downloading;
    entry.error = null;
    entry.speedBytesPerSec = 0;
    notifyListeners();

    try {
      final base = await _resolveBaseDir();
      final dir = Directory('$base/${entry.id}');
      await dir.create(recursive: true);

      if (entry.audioOnly) {
        final audioUri = await api.audio(entry.video);
        final audioFile = '${dir.path}/audio.m4a';
        await _downloadFile(
          audioUri.toString(),
          audioFile,
          token,
          onProgress: (received, total, speed) {
            entry.receivedBytes = received;
            entry.totalBytes = total;
            entry.speedBytesPerSec = speed;
            notifyListeners();
          },
        );
        entry.audioPath = audioFile;
        final size = File(audioFile).lengthSync();
        entry.receivedBytes = size;
        entry.totalBytes = size;
      } else {
        final pair = await api.streams(entry.video, qn: entry.quality);
        final videoFile = '${dir.path}/video.m4s';
        final audioFile = '${dir.path}/audio.m4s';
        int videoReceived = 0, videoTotal = 0;
        await _downloadFile(
          pair.video.toString(),
          videoFile,
          token,
          onProgress: (received, total, speed) {
            videoReceived = received;
            videoTotal = total;
            entry.receivedBytes = received;
            entry.totalBytes = total > 0 ? (total * 1.15).round() : 0;
            entry.speedBytesPerSec = speed;
            notifyListeners();
          },
        );
        final vSize = File(videoFile).lengthSync();
        videoReceived = vSize;
        videoTotal = vSize;
        await _downloadFile(
          pair.audio.toString(),
          audioFile,
          token,
          onProgress: (received, total, speed) {
            entry.receivedBytes = videoReceived + received;
            entry.totalBytes = total > 0 ? videoTotal + total : 0;
            entry.speedBytesPerSec = speed;
            notifyListeners();
          },
        );
        entry.videoPath = videoFile;
        entry.audioPath = audioFile;
        final totalSize = vSize + File(audioFile).lengthSync();
        entry.receivedBytes = totalSize;
        entry.totalBytes = totalSize;
      }

      entry.status = DownloadStatus.completed;
      entry.speedBytesPerSec = 0;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        if (_pausing.remove(entry.id)) {
          entry.status = DownloadStatus.paused;
        } else {
          entry.status = DownloadStatus.canceled;
        }
      } else {
        entry.status = DownloadStatus.failed;
        entry.error = '下载失败，点击继续可断点续传';
      }
      entry.speedBytesPerSec = 0;
    } catch (e) {
      if (_pausing.remove(entry.id)) {
        entry.status = DownloadStatus.paused;
      } else {
        entry.status = DownloadStatus.failed;
        entry.error = e is BiliException ? e.message : '下载失败，请重试';
      }
      entry.speedBytesPerSec = 0;
    } finally {
      _tokens.remove(entry.id);
      _running.remove(entry.id);
      if (entry.status == DownloadStatus.canceled) {
        _entries.removeWhere((e) => e.id == entry.id);
        await _deleteFiles(entry);
      }
      notifyListeners();
      await _persist();
      _pumpQueue();
    }
  }

  Future<void> _downloadFile(
    String url,
    String savePath,
    CancelToken token, {
    required void Function(int received, int total, double speed) onProgress,
  }) async {
    final targetFile = File(savePath);
    if (targetFile.existsSync() && targetFile.lengthSync() > 0) {
      final size = targetFile.lengthSync();
      onProgress(size, size, 0);
      return;
    }

    final partFile = File('$savePath.part');
    int existingBytes = partFile.existsSync() ? partFile.lengthSync() : 0;
    final response = await _dio.get<ResponseBody>(
      url,
      cancelToken: token,
      options: Options(
        responseType: ResponseType.stream,
        headers: existingBytes > 0 ? {'Range': 'bytes=$existingBytes-'} : null,
        validateStatus: (code) =>
            code != null && (code == 200 || code == 206 || code == 416),
      ),
    );
    final status = response.statusCode ?? 200;
    final range = response.headers.value('content-range') ?? '';
    final length = int.tryParse(response.headers.value('content-length') ?? '');
    final body = response.data!;
    final partial = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(range);
    final total = int.tryParse(partial?.group(3) ?? '') ?? 0;
    if (status == 416 ||
        (status == 206 &&
            (total <= existingBytes ||
                int.tryParse(partial?.group(1) ?? '') != existingBytes ||
                int.tryParse(partial?.group(2) ?? '') != total - 1 ||
                (length != null && length != total - existingBytes)))) {
      await body.stream.listen(null).cancel();
      if (existingBytes == 0) throw const BiliException('下载范围异常，请重试');
      if (status == 416 && range == 'bytes */$existingBytes') {
        await partFile.rename(savePath);
        onProgress(existingBytes, existingBytes, 0);
        return;
      }
      // Discard an incompatible partial and retry once without a Range header.
      await partFile.delete();
      return _downloadFile(url, savePath, token, onProgress: onProgress);
    }
    final isResume = status == 206 && existingBytes > 0;
    if (!isResume) existingBytes = 0;
    final totalBytes = status == 206 ? total : length ?? 0;

    final sink = partFile.openWrite(
      mode: isResume ? FileMode.append : FileMode.write,
    );
    int received = existingBytes;
    int lastBytes = received;
    var lastTime = DateTime.now();
    try {
      await for (final chunk in body.stream) {
        if (token.isCancelled) {
          throw DioException.requestCancelled(
            requestOptions: response.requestOptions,
            reason: token.cancelError?.error ?? 'canceled',
          );
        }
        sink.add(chunk);
        received += chunk.length;
        final now = DateTime.now();
        final elapsedMs = now.difference(lastTime).inMilliseconds;
        if (elapsedMs >= 250 || (totalBytes > 0 && received >= totalBytes)) {
          final speed = elapsedMs > 0
              ? (received - lastBytes) * 1000.0 / elapsedMs
              : 0.0;
          lastBytes = received;
          lastTime = now;
          onProgress(received, totalBytes, speed < 0 ? 0 : speed);
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (received == 0 ||
        (totalBytes > 0 && received != totalBytes) ||
        await partFile.length() != received) {
      throw const BiliException('下载文件长度异常，请重试');
    }
    await partFile.rename(savePath);
    onProgress(received, totalBytes > 0 ? totalBytes : received, 0);
  }

  Future<void> cancel(String id) async {
    _pausing.remove(id);
    _queue.removeWhere((j) => j.entry.id == id);
    _tokens[id]?.cancel('user');
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry != null && entry.status != DownloadStatus.downloading) {
      _entries.remove(entry);
      await _deleteFiles(entry);
      notifyListeners();
      await _persist();
    }
  }

  Future<void> remove(String id) async {
    _pausing.remove(id);
    _queue.removeWhere((j) => j.entry.id == id);
    _tokens[id]?.cancel('delete');
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    _entries.remove(entry);
    await _deleteFiles(entry);
    notifyListeners();
    await _persist();
  }

  Future<void> clearAll() async {
    _pausing.clear();
    _queue.clear();
    for (final token in _tokens.values) {
      token.cancel('clear');
    }
    _tokens.clear();
    _running.clear();
    final copy = List<DownloadEntry>.of(_entries);
    _entries.clear();
    for (final entry in copy) {
      await _deleteFiles(entry);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> _deleteFiles(DownloadEntry entry) async {
    try {
      final base = await _resolveBaseDir();
      if (RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(entry.id)) {
        final dir = Directory('$base/${entry.id}');
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      }
    } catch (_) {
      /* Ignore file cleanup failures. */
    }
  }

  Future<void> _persist() async {
    try {
      await prefs.setString(
        storageKey,
        jsonEncode(_entries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      /* Ignore storage write failures. */
    }
  }

  void resetForTest() {
    _pausing.clear();
    _queue.clear();
    for (final t in _tokens.values) {
      t.cancel();
    }
    _tokens.clear();
    _running.clear();
    _entries.clear();
    _loaded = false;
    _baseDir = null;
  }
}

final downloadManager = DownloadManager();
