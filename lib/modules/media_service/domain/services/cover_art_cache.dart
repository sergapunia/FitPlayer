import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/cloud_request_retry.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/embedded_cover_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_cover_picker.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_cover_resolver.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class CoverArt {
  final String? networkUrl;
  final Uint8List? bytes;

  const CoverArt.network(this.networkUrl) : bytes = null;
  const CoverArt.memory(this.bytes) : networkUrl = null;

  bool get hasImage =>
      (networkUrl != null && networkUrl!.isNotEmpty) ||
      (bytes != null && bytes!.isNotEmpty);
}

class CoverArtCache {
  CoverArtCache._();
  static final CoverArtCache instance = CoverArtCache._();

  static const _audioExt = ['.mp3', '.m4a', '.flac', '.wav', '.aac', '.ogg'];
  static const _maxDirCoverParallel = 5;
  static const _confirmedMissTtl = Duration(minutes: 3);

  final CloudStorageRepository _repo = CloudStorageRepository.shared;
  final FolderCoverPicker _picker = const FolderCoverPicker();
  final FolderCoverResolver _resolver = const FolderCoverResolver();
  final Map<String, String?> _byFolder = {};
  final Map<String, Future<String?>> _folderInFlight = {};
  final Map<String, Future<CoverArt?>> _musicFolderInFlight = {};
  final Map<String, Future<CoverArt?>> _dirCoverInFlight = {};
  final Map<String, CoverArt> _dirCoverMemory = {};
  final Map<String, DateTime> _dirCoverMissUntil = {};

  int _dirCoverActive = 0;
  final List<Completer<void>> _dirCoverWaiters = [];
  Directory? _dirCoverCacheDir;

  static bool isMusicFolderName(String name) {
    final n = name.toLowerCase().replaceAll('_', ' ').trim();
    if (n == 'music' || n == 'audio' || n == 'tracks') return true;
    return n.contains('music') || n.endsWith(' audio');
  }

  static bool isAudioFileName(String name) {
    final n = name.toLowerCase();
    return _audioExt.any(n.endsWith);
  }

  String folderPathOf(String resourcePath) {
    final normalized = resourcePath.endsWith('/')
        ? resourcePath.substring(0, resourcePath.length - 1)
        : resourcePath;
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return normalized;
    final parent = normalized.substring(0, idx);
    if (parent == 'disk:' || parent.isEmpty) return normalized;
    return parent;
  }

  String _normalizeDirKey(String directoryPath) {
    return directoryPath.endsWith('/')
        ? directoryPath.substring(0, directoryPath.length - 1)
        : directoryPath;
  }

  String _cacheKey(String directoryPath) =>
      _normalizeDirKey(directoryPath).replaceAll(RegExp(r'[/\\:\s]+'), '_');

  Future<Directory> _dirCoverDir() async {
    if (_dirCoverCacheDir != null) return _dirCoverCacheDir!;
    final root = await getApplicationSupportDirectory();
    _dirCoverCacheDir = Directory(p.join(root.path, 'folder_covers'));
    if (!await _dirCoverCacheDir!.exists()) {
      await _dirCoverCacheDir!.create(recursive: true);
    }
    return _dirCoverCacheDir!;
  }

  Future<File> _dirCoverFile(String directoryPath) async {
    final dir = await _dirCoverDir();
    return File(p.join(dir.path, '${_cacheKey(directoryPath)}.img'));
  }

  Future<CoverArt?> coverFast({
    required String resourcePath,
    required String fileName,
    bool isDirectory = false,
    String? fallbackPreview,
  }) async {
    if (fallbackPreview != null && fallbackPreview.isNotEmpty) {
      return CoverArt.network(fallbackPreview);
    }
    if (!resourcePath.startsWith('disk:')) return null;

    if (isDirectory) {
      return coverForDirectory(resourcePath);
    }

    final folder = folderPathOf(resourcePath);
    final url = await coverForFolder(folderPath: folder, hintFileName: fileName);
    if (url != null && url.isNotEmpty) {
      return CoverArt.network(url);
    }
    return null;
  }

  void invalidateMisses() {
    _dirCoverMissUntil.clear();
    _byFolder.removeWhere((_, url) => url == null);
  }

  /// Сброс памяти и диска обложек папок — для тестов «как новое устройство».
  Future<void> clearAll() async {
    _byFolder.clear();
    _folderInFlight.clear();
    _musicFolderInFlight.clear();
    _dirCoverInFlight.clear();
    _dirCoverMemory.clear();
    _dirCoverMissUntil.clear();
    _dirCoverCacheDir = null;
    try {
      final root = await getApplicationSupportDirectory();
      final dir = Directory(p.join(root.path, 'folder_covers'));
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e) {
      log('Directory cover cache clear failed: $e', name: 'cover');
    }
  }

  Future<Map<String, CoverArt>> prefetchDirectories(List<String> paths) async {
    final result = <String, CoverArt>{};
    await Future.wait(
      paths.map((path) async {
        final art = await coverForDirectory(path);
        if (art != null && art.hasImage) {
          result[_normalizeDirKey(path)] = art;
        }
      }),
    );
    return result;
  }

  Future<CoverArt?> coverForDirectory(String directoryPath) {
    final key = _normalizeDirKey(directoryPath);
    final cached = _dirCoverMemory[key];
    if (cached != null) {
      return Future.value(cached);
    }
    final missUntil = _dirCoverMissUntil[key];
    if (missUntil != null && DateTime.now().isBefore(missUntil)) {
      return Future.value(null);
    }
    final pending = _dirCoverInFlight[key];
    if (pending != null) return pending;

    final future = () async {
      await _acquireDirCoverSlot();
      try {
        final disk = await _dirCoverFile(key);
        if (await disk.exists()) {
          final bytes = await disk.readAsBytes();
          if (bytes.isNotEmpty) {
            final art = CoverArt.memory(bytes);
            _dirCoverMemory[key] = art;
            log('Directory cover cache hit: $key', name: 'cover');
            return art;
          }
        }

        final resolved = await _resolveDirectoryCoverUrl(key);
        if (resolved == null || resolved.isEmpty) {
          _dirCoverMissUntil[key] =
              DateTime.now().add(_confirmedMissTtl);
          return null;
        }

        final bytes = await _downloadPreviewBytes(resolved);
        if (bytes != null && bytes.isNotEmpty) {
          try {
            await disk.writeAsBytes(bytes, flush: true);
          } catch (e) {
            log('Directory cover disk write failed: $e', name: 'cover');
          }
          final art = CoverArt.memory(bytes);
          _dirCoverMemory[key] = art;
          return art;
        }

        final art = CoverArt.network(resolved);
        _dirCoverMemory[key] = art;
        return art;
      } catch (e) {
        log('Directory cover failed $key: $e', name: 'cover');
        return null;
      } finally {
        _dirCoverInFlight.remove(key);
        _releaseDirCoverSlot();
      }
    }();

    _dirCoverInFlight[key] = future;
    return future;
  }

  Future<void> _acquireDirCoverSlot() async {
    if (_dirCoverActive < _maxDirCoverParallel) {
      _dirCoverActive++;
      return;
    }
    final c = Completer<void>();
    _dirCoverWaiters.add(c);
    await c.future;
    _dirCoverActive++;
  }

  void _releaseDirCoverSlot() {
    _dirCoverActive = (_dirCoverActive - 1).clamp(0, _maxDirCoverParallel);
    if (_dirCoverWaiters.isEmpty) return;
    final next = _dirCoverWaiters.removeAt(0);
    if (!next.isCompleted) next.complete();
  }

  Future<String?> _resolveDirectoryCoverUrl(String key) async {
    final files = await _repo.fetchFiles(path: key);
    final local = _resolver.resolve(
      files: files,
      imageUrlOf: (_) => null,
    );
    if (local.hasImage) {
      log('Directory cover from ${local.source} in $key', name: 'cover');
      return local.url;
    }
    final imageFile = _picker.pickImageFile(files);
    if (imageFile != null) {
      final uri = await _repo.getDownloadUrl(path: imageFile.path);
      return uri.toString();
    }

    final children = _picker.childDirsToProbe(
      files,
      skipDir: isMusicFolderName,
    );
    final childListings = <String, List<DiskResource>>{};
    var childErrors = 0;
    for (final child in children) {
      final childKey = _normalizeDirKey(child.path);
      try {
        childListings[childKey] = await _repo.fetchFiles(path: childKey);
      } catch (e) {
        childErrors++;
        log('Child cover probe failed $childKey: $e', name: 'cover');
      }
    }

    final fromChildren = _resolver.resolve(
      files: files,
      childListings: childListings,
      imageUrlOf: (_) => null,
    );
    if (fromChildren.hasImage) {
      log(
        'Directory cover from ${fromChildren.source} for $key',
        name: 'cover',
      );
      return fromChildren.url;
    }

    for (final child in children) {
      final childKey = _normalizeDirKey(child.path);
      final childFiles = childListings[childKey];
      if (childFiles == null) continue;
      final childImage = _picker.pickImageFile(childFiles);
      if (childImage == null) continue;
      if (childImage.preview != null && childImage.preview!.isNotEmpty) {
        return childImage.preview;
      }
      try {
        final uri = await _repo.getDownloadUrl(path: childImage.path);
        return uri.toString();
      } catch (e) {
        childErrors++;
        log('Child cover download url failed $childKey: $e', name: 'cover');
      }
    }

    if (childErrors > 0) {
      throw StateError(
        'Directory cover probes failed ($childErrors) for $key',
      );
    }

    log('Directory cover NOT found for $key', name: 'cover');
    return null;
  }

  Future<Uint8List?> _downloadPreviewBytes(String url) async {
    try {
      return await CloudRequestRetry.run(
        attempts: 3,
        action: () async {
          final headers =
              CloudStorageRepository.shared.previewHeadersForUrl(url) ??
                  const <String, String>{};
          var response = await http
              .get(Uri.parse(url), headers: headers)
              .timeout(const Duration(seconds: 15));
          if (response.statusCode < 200 || response.statusCode > 299) {
            response = await http
                .get(Uri.parse(url))
                .timeout(const Duration(seconds: 15));
          }
          if (response.statusCode == 429 || response.statusCode >= 500) {
            throw HttpException(
              'Status code: ${response.statusCode}',
              uri: Uri.parse(url),
            );
          }
          if (response.statusCode >= 200 &&
              response.statusCode <= 299 &&
              response.bodyBytes.isNotEmpty) {
            return response.bodyBytes;
          }
          throw HttpException(
            'Status code: ${response.statusCode}',
            uri: Uri.parse(url),
          );
        },
      );
    } catch (e) {
      log('Directory cover download failed: $e', name: 'cover');
      return null;
    }
  }

  Future<CoverArt?> tryEmbeddedLocal(String localFilePath) async {
    final bytes =
        await EmbeddedCoverService.instance.fromLocalPath(localFilePath);
    if (bytes != null && bytes.isNotEmpty) {
      log('Using local embedded cover', name: 'cover');
      return CoverArt.memory(bytes);
    }
    return null;
  }

  Future<CoverArt?> tryEmbeddedRemote(String diskPath) async {
    try {
      final bytes =
          await EmbeddedCoverService.instance.fromYandexPath(diskPath);
      if (bytes != null && bytes.isNotEmpty) {
        return CoverArt.memory(bytes);
      }
    } catch (e) {
      log('Embedded remote failed: $e', name: 'cover');
    }
    return null;
  }

  Future<CoverArt?> tryMusicFolderCover(String folderDiskPath) {
    final key = _normalizeDirKey(folderDiskPath);
    final pending = _musicFolderInFlight[key];
    if (pending != null) return pending;

    final future = () async {
      try {
        final hinted = EmbeddedCoverService.instance.peekFolderArt(key);
        if (hinted != null && hinted.isNotEmpty) {
          return CoverArt.memory(hinted);
        }

        final files = await _repo.fetchFiles(path: key);
        final tracks = files
            .where((f) => f.type != 'dir' && isAudioFileName(f.name))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        if (tracks.isEmpty) {
          log('Music folder has no tracks: $key', name: 'cover');
          return null;
        }
        log(
          'Music folder cover from first track: ${tracks.first.name}',
          name: 'cover',
        );
        return tryEmbeddedRemote(tracks.first.path);
      } catch (e) {
        log('Music folder cover failed: $e', name: 'cover');
        return null;
      } finally {
        _musicFolderInFlight.remove(key);
      }
    }();

    _musicFolderInFlight[key] = future;
    return future;
  }

  Future<String?> coverForFolder({
    required String folderPath,
    String hintFileName = '',
  }) {
    if (!folderPath.startsWith('disk:')) {
      return Future.value(null);
    }
    if (_byFolder.containsKey(folderPath)) {
      return Future.value(_byFolder[folderPath]);
    }
    final pending = _folderInFlight[folderPath];
    if (pending != null) return pending;

    final future = _repo
        .findAlbumArt(hintFileName, folderPath)
        .then((url) {
          _byFolder[folderPath] = url;
          _folderInFlight.remove(folderPath);
          return url;
        })
        .catchError((Object e, StackTrace st) {
          log('Cover fetch failed $folderPath: $e', name: 'cover', error: e);
          _folderInFlight.remove(folderPath);
          return null;
        });
    _folderInFlight[folderPath] = future;
    return future;
  }
}
