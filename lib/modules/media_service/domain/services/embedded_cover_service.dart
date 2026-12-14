import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Достаёт встроенную обложку из метаданных аудио.
/// Remote — ограниченный параллелизм, кэш на диск, шаринг внутри папки.
class EmbeddedCoverService {
  EmbeddedCoverService._();
  static final EmbeddedCoverService instance = EmbeddedCoverService._();

  static const _maxRemoteParallel = 3;
  static const _rangeBytes = 512 * 1024;

  final Map<String, Uint8List?> _memory = {};
  final Map<String, Future<Uint8List?>> _inFlight = {};
  /// Одна обложка альбома на папку (у LM часто одинаковая во всех треках).
  final Map<String, Uint8List> _artByFolder = {};
  int _remoteActive = 0;
  final List<Completer<void>> _remoteWaiters = [];
  Directory? _cacheDir;

  Future<Directory> _dir() async {
    if (_cacheDir != null) return _cacheDir!;
    final root = await getApplicationSupportDirectory();
    _cacheDir = Directory(p.join(root.path, 'embedded_covers'));
    if (!await _cacheDir!.exists()) {
      await _cacheDir!.create(recursive: true);
    }
    return _cacheDir!;
  }

  Future<void> clearAll() async {
    _memory.clear();
    _inFlight.clear();
    _artByFolder.clear();
    _cacheDir = null;
    try {
      final root = await getApplicationSupportDirectory();
      final dir = Directory(p.join(root.path, 'embedded_covers'));
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e) {
      log('Embedded cover cache clear failed: $e', name: 'cover');
    }
  }

  String _key(String resourcePath) =>
      resourcePath.replaceAll(RegExp(r'[/\\:\s]+'), '_');

  String _folderOf(String resourcePath) {
    final normalized = resourcePath.endsWith('/')
        ? resourcePath.substring(0, resourcePath.length - 1)
        : resourcePath;
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return normalized;
    final parent = normalized.substring(0, idx);
    if (parent == 'disk:' || parent.isEmpty) return normalized;
    return parent;
  }

  Future<File> _cacheFile(String resourcePath) async {
    final dir = await _dir();
    return File(p.join(dir.path, '${_key(resourcePath)}.img'));
  }

  Future<File> _missFile(String resourcePath) async {
    final dir = await _dir();
    return File(p.join(dir.path, '${_key(resourcePath)}.miss'));
  }

  void _wakeOneWaiter() {
    if (_remoteWaiters.isEmpty) return;
    final next = _remoteWaiters.removeAt(0);
    if (!next.isCompleted) next.complete();
  }

  /// После появления обложки папки будим ВСЕХ — иначе часть зависает в очереди.
  void _wakeAllWaiters() {
    if (_remoteWaiters.isEmpty) return;
    final list = List<Completer<void>>.from(_remoteWaiters);
    _remoteWaiters.clear();
    for (final c in list) {
      if (!c.isCompleted) c.complete();
    }
  }

  void _rememberFolderArt(String folder, Uint8List bytes) {
    final wasMissing = !_artByFolder.containsKey(folder);
    _artByFolder.putIfAbsent(folder, () => bytes);
    if (wasMissing) {
      _wakeAllWaiters();
    }
  }

  /// Уже известная обложка папки (после загрузки любого трека из неё).
  Uint8List? peekFolderArt(String folderPath) {
    final key = folderPath.endsWith('/')
        ? folderPath.substring(0, folderPath.length - 1)
        : folderPath;
    return _artByFolder[key];
  }

  Future<Uint8List?> fromLocalPath(String localPath) {
    return _cached(localPath, () async {
      final file = File(localPath);
      if (!await file.exists()) return null;
      return _readPictures(file);
    });
  }

  Future<Uint8List?> fromYandexPath(String diskPath) {
    final folder = _folderOf(diskPath);
    final shared = _artByFolder[folder];
    if (shared != null) {
      return _cached(diskPath, () async => shared);
    }
    return _cached(diskPath, () => _downloadWithPool(diskPath));
  }

  Future<Uint8List?> _cached(
    String key,
    Future<Uint8List?> Function() loader,
  ) {
    if (_memory.containsKey(key)) {
      final cached = _memory[key];
      if (cached != null) return Future.value(cached);
      // null в памяти — всё равно пробуем шаринг папки.
      if (key.startsWith('disk:')) {
        final shared = _artByFolder[_folderOf(key)];
        if (shared != null) {
          _memory[key] = shared;
          return Future.value(shared);
        }
      }
      return Future.value(null);
    }
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = () async {
      try {
        final miss = await _missFile(key);
        if (await miss.exists()) {
          try {
            await miss.delete();
          } catch (_) {}
        }
        final disk = await _cacheFile(key);
        if (await disk.exists()) {
          final bytes = await disk.readAsBytes();
          if (bytes.isNotEmpty) {
            _memory[key] = bytes;
            if (key.startsWith('disk:')) {
              _rememberFolderArt(_folderOf(key), bytes);
            }
            return bytes;
          }
        }
        // Ещё раз шаринг — сосед мог успеть, пока читали диск.
        if (key.startsWith('disk:')) {
          final shared = _artByFolder[_folderOf(key)];
          if (shared != null) {
            _memory[key] = shared;
            await disk.writeAsBytes(shared, flush: true);
            return shared;
          }
        }
        final bytes = await loader();
        if (bytes != null && bytes.isNotEmpty) {
          _memory[key] = bytes;
          await disk.writeAsBytes(bytes, flush: true);
        }
        // null для disk: не кэшируем в памяти — иначе вечный «нет обложки».
        return bytes;
      } catch (e, st) {
        log(
          'Embedded cover error ($key): $e',
          name: 'cover',
          error: e,
          stackTrace: st,
        );
        return null;
      } finally {
        _inFlight.remove(key);
      }
    }();

    _inFlight[key] = future;
    return future;
  }

  Future<Uint8List?> _downloadWithPool(String diskPath) async {
    final folder = _folderOf(diskPath);
    final shared = _artByFolder[folder];
    if (shared != null) return shared;

    while (_remoteActive >= _maxRemoteParallel) {
      final gate = Completer<void>();
      _remoteWaiters.add(gate);
      await gate.future;
      final again = _artByFolder[folder];
      if (again != null) return again;
    }

    _remoteActive++;
    try {
      final sharedAfterWait = _artByFolder[folder];
      if (sharedAfterWait != null) return sharedAfterWait;

      final bytes = await _downloadAndParse(diskPath);
      if (bytes != null && bytes.isNotEmpty) {
        _rememberFolderArt(folder, bytes);
      }
      return bytes;
    } finally {
      _remoteActive--;
      _wakeOneWaiter();
    }
  }

  Future<Uint8List?> _downloadAndParse(String diskPath) async {
    final uri = await CloudStorageRepository.shared.getDownloadUrl(path: diskPath);
    final authHeaders =
        CloudStorageRepository.shared.authHeadersForUrl(uri.toString());
    final response = await http
        .get(
          uri,
          headers: {
            ...?authHeaders,
            'Range': 'bytes=0-${_rangeBytes - 1}',
          },
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200 && response.statusCode != 206) {
      log(
        'Embedded range HTTP ${response.statusCode} for $diskPath',
        name: 'cover',
      );
      return null;
    }
    final tmpDir = await getTemporaryDirectory();
    final tmp = File(p.join(tmpDir.path, 'meta_${_key(diskPath)}.bin'));
    try {
      await tmp.writeAsBytes(response.bodyBytes, flush: true);
      final art = _readPictures(tmp);
      if (art != null) {
        log(
          'Embedded cover OK for $diskPath (${art.length} bytes)',
          name: 'cover',
        );
        return art;
      }
    } finally {
      if (await tmp.exists()) {
        try {
          await tmp.delete();
        } catch (_) {}
      }
    }
    log('No embedded cover in metadata for $diskPath', name: 'cover');
    return null;
  }

  Uint8List? _readPictures(File file) {
    try {
      final meta = readMetadata(file, getImage: true);
      if (meta.pictures.isEmpty) return null;
      for (final pic in meta.pictures) {
        if (pic.pictureType == PictureType.coverFront) {
          return pic.bytes;
        }
      }
      return meta.pictures.first.bytes;
    } catch (e) {
      log('readMetadata failed ${file.path}: $e', name: 'cover');
      return null;
    }
  }
}
