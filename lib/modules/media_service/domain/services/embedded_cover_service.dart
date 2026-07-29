import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Достаёт встроенную обложку из метаданных аудио.
/// Remote — по одному запросу, маленький range, кэш «нет обложки».
class EmbeddedCoverService {
  EmbeddedCoverService._();
  static final EmbeddedCoverService instance = EmbeddedCoverService._();

  final Map<String, Uint8List?> _memory = {};
  final Map<String, Future<Uint8List?>> _inFlight = {};
  Future<void> _remoteChain = Future.value();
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

  String _key(String resourcePath) =>
      resourcePath.replaceAll(RegExp(r'[/\\:\s]+'), '_');

  Future<File> _cacheFile(String resourcePath) async {
    final dir = await _dir();
    return File(p.join(dir.path, '${_key(resourcePath)}.img'));
  }

  Future<File> _missFile(String resourcePath) async {
    final dir = await _dir();
    return File(p.join(dir.path, '${_key(resourcePath)}.miss'));
  }

  Future<Uint8List?> fromLocalPath(String localPath) {
    return _cached(localPath, () async {
      final file = File(localPath);
      if (!await file.exists()) return null;
      return _readPictures(file);
    });
  }

  Future<Uint8List?> fromYandexPath(String diskPath) {
    return _cached(diskPath, () => _downloadSerialized(diskPath));
  }

  Future<Uint8List?> _cached(
    String key,
    Future<Uint8List?> Function() loader,
  ) {
    if (_memory.containsKey(key)) {
      return Future.value(_memory[key]);
    }
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = () async {
      try {
        final miss = await _missFile(key);
        if (await miss.exists()) {
          _memory[key] = null;
          return null;
        }
        final disk = await _cacheFile(key);
        if (await disk.exists()) {
          final bytes = await disk.readAsBytes();
          if (bytes.isNotEmpty) {
            _memory[key] = bytes;
            return bytes;
          }
        }
        final bytes = await loader();
        _memory[key] = bytes;
        if (bytes != null && bytes.isNotEmpty) {
          await disk.writeAsBytes(bytes, flush: true);
        } else {
          await miss.writeAsString('1', flush: true);
        }
        return bytes;
      } catch (e, st) {
        log(
          'Embedded cover error ($key): $e',
          name: 'cover',
          error: e,
          stackTrace: st,
        );
        _memory[key] = null;
        return null;
      } finally {
        _inFlight.remove(key);
      }
    }();

    _inFlight[key] = future;
    return future;
  }

  Future<Uint8List?> _downloadSerialized(String diskPath) {
    final completer = Completer<Uint8List?>();
    _remoteChain = _remoteChain.then((_) async {
      try {
        final result = await _downloadAndParse(diskPath);
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<Uint8List?> _downloadAndParse(String diskPath) async {
    final uri = await YandexDiskAPI.shared.getDownloadUrl(path: diskPath);
    const size = 512 * 1024;
    final response = await http
        .get(uri, headers: {'Range': 'bytes=0-${size - 1}'})
        .timeout(const Duration(seconds: 4));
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
