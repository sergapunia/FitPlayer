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

  final YandexDiscRepository _repo = YandexDiscRepository();
  final Map<String, String?> _byFolder = {};
  final Map<String, Future<String?>> _folderInFlight = {};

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
    // Локальные пути (/data/..., C:\...) не ходим в API Яндекса.
    if (!resourcePath.startsWith('disk:')) return null;

    final folder = folderPathOf(resourcePath);
    final url = await coverForFolder(folderPath: folder, hintFileName: fileName);
    if (url != null && url.isNotEmpty) {
      return CoverArt.network(url);
    }
    return null;
  }

  /// Локальные файлы: метаданные с диска (быстро). Remote — не трогаем.
  Future<CoverArt?> tryEmbeddedLocal(String localFilePath) async {
    final bytes =
        await EmbeddedCoverService.instance.fromLocalPath(localFilePath);
    if (bytes != null && bytes.isNotEmpty) {
      log('Using local embedded cover', name: 'cover');
      return CoverArt.memory(bytes);
    }
    return null;
  }

  /// Remote метаданные — только по явному запросу (плеер), с таймаутом.
  Future<CoverArt?> tryEmbeddedRemote(String diskPath) async {
    try {
      final bytes = await EmbeddedCoverService.instance
          .fromYandexPath(diskPath)
          .timeout(const Duration(seconds: 4), onTimeout: () {
        log('Embedded remote timeout: $diskPath', name: 'cover');
        return null;
      });
      if (bytes != null && bytes.isNotEmpty) {
        return CoverArt.memory(bytes);
      }
    } catch (e) {
      log('Embedded remote failed: $e', name: 'cover');
    }
    return null;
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
