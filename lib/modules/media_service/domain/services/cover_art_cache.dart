import 'dart:typed_data';

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/embedded_cover_service.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disc_repo.dart';

/// Результат поиска обложки: сеть или байты из метаданных.
class CoverArt {
  final String? networkUrl;
  final Uint8List? bytes;

  const CoverArt.network(this.networkUrl) : bytes = null;
  const CoverArt.memory(this.bytes) : networkUrl = null;

  bool get hasImage =>
      (networkUrl != null && networkUrl!.isNotEmpty) ||
      (bytes != null && bytes!.isNotEmpty);
}

/// Обложки: картинка в папке / метаданные; без fallback на preview видео.
class CoverArtCache {
  CoverArtCache._();
  static final CoverArtCache instance = CoverArtCache._();

  static const _audioExt = ['.mp3', '.m4a', '.flac', '.wav', '.aac', '.ogg'];

  final YandexDiscRepository _repo = YandexDiscRepository();
  final Map<String, String?> _byFolder = {};
  final Map<String, Future<String?>> _folderInFlight = {};
  final Map<String, Future<CoverArt?>> _musicFolderInFlight = {};

  /// Папка с треками: MUSIC, BODYPUMP 138 MUSIC, …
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

  /// Быстрый путь для списка: только готовый preview / папка, без скачивания mp3.
  Future<CoverArt?> coverFast({
    required String resourcePath,
    required String fileName,
    bool isDirectory = false,
    String? fallbackPreview,
  }) async {
    if (fallbackPreview != null && fallbackPreview.isNotEmpty) {
      return CoverArt.network(fallbackPreview);
    }
    if (isDirectory) return null;
    if (!resourcePath.startsWith('disk:')) return null;

    final folder = folderPathOf(resourcePath);
    final url = await coverForFolder(folderPath: folder, hintFileName: fileName);
    if (url != null && url.isNotEmpty) {
      return CoverArt.network(url);
    }
    return null;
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

  /// Обложка MUSIC-папки: ID3 первого трека внутри.
  Future<CoverArt?> tryMusicFolderCover(String folderDiskPath) {
    final key = folderDiskPath.endsWith('/')
        ? folderDiskPath.substring(0, folderDiskPath.length - 1)
        : folderDiskPath;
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
          _byFolder[folderPath] = null;
          _folderInFlight.remove(folderPath);
          return null;
        });
    _folderInFlight[folderPath] = future;
    return future;
  }
}
