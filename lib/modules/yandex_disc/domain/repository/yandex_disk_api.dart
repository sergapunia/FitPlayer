import 'dart:convert';
import 'package:fitplayer_flutter/core/domain/services/cloud_request_retry.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../../core/domain/models/disk_info.dart';
import '../../../../core/domain/models/disk_resource.dart';

enum YandexDiskApiErrorType {
  invalidUrl,
  requestFailed,
  invalidResponse,
  decodingError,
  unauthorized,
  notFound,
}

class YandexDiskApiError implements Exception {
  final YandexDiskApiErrorType type;
  final String? message;

  YandexDiskApiError(this.type, [this.message]);

  @override
  String toString() => 'YandexDiskApiError: $type ${message ?? ''}';
}

class YandexDiskAPI {
  static final YandexDiskAPI shared = YandexDiskAPI._();
  static const _baseUrl = 'https://cloud-api.yandex.net/v1/disk';
  String? _token;

  /// Только склейка параллельных запросов. Листинг папок не кэшируем:
  /// файлы на Диске могут добавиться в любой момент.
  final Map<String, Future<List<DiskResource>>> _listInFlight = {};

  YandexDiskAPI._();

  void configure(String token) {
    _token = token;
  }

  /// Заголовки для Image.network превью (если CDN требует OAuth).
  Map<String, String>? get previewHeaders {
    if (_token == null || _token!.isEmpty) return null;
    return {'Authorization': 'OAuth $_token'};
  }

  /// Лучший preview из списка: Masterclass → видео → любой файл с preview.
  String? pickFolderCoverPreview(List<DiskResource> files) {
    String? master;
    String? video;
    String? other;
    for (final file in files) {
      if (file.preview == null || file.preview!.isEmpty) continue;
      final n = file.name.toLowerCase();
      final isVideo = _videoExt.any(n.endsWith);
      if (n.contains('masterclass') || n.contains('master')) {
        master ??= file.preview;
      } else if (isVideo) {
        video ??= file.preview;
      } else if (file.type != 'dir') {
        other ??= file.preview;
      }
    }
    return master ?? video ?? other;
  }

  /// Для файлов без своего preview: видео/pdf/папки берут обложку папки.
  /// Аудио и MUSIC-папки — нет (обложка из ID3 треков).
  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String currentPath,
  }) async {
    var folderCover = pickFolderCoverPreview(files);
    if (folderCover == null) {
      final parent = _parentPath(currentPath);
      final stopAt = 'disk:/$baseFolderYandex';
      if (parent != null && _normalize(parent) != _normalize(stopAt)) {
        try {
          final parentFiles = await fetchFiles(path: parent);
          folderCover = pickFolderCoverPreview(parentFiles);
          if (folderCover != null) {
            log(
              'Folder cover from parent $parent for $currentPath',
              name: 'cover',
            );
          }
        } catch (e) {
          log('Parent cover lookup failed: $e', name: 'cover');
        }
      }
    } else {
      log('Folder cover from current $currentPath', name: 'cover');
    }

    if (folderCover == null) return files;

    return files.map((file) {
      if (file.preview != null && file.preview!.isNotEmpty) return file;
      final n = file.name.toLowerCase();
      final isAudio =
          n.endsWith('.mp3') ||
          n.endsWith('.m4a') ||
          n.endsWith('.flac') ||
          n.endsWith('.wav') ||
          n.endsWith('.aac') ||
          n.endsWith('.ogg');
      if (isAudio) return file;
      // MUSIC-папка: не ставим preview видео — обложку даст первый трек.
      if (file.type == 'dir' && _isMusicFolderName(file.name)) return file;
      if (file.type == 'dir' ||
          _videoExt.any(n.endsWith) ||
          n.endsWith('.pdf')) {
        return file.copyWith(preview: folderCover);
      }
      return file;
    }).toList();
  }

  static bool _isMusicFolderName(String name) {
    final n = name.toLowerCase().replaceAll('_', ' ').trim();
    if (n == 'music' || n == 'audio' || n == 'tracks') return true;
    return n.contains('music') || n.endsWith(' audio');
  }

  Map<String, String> _headers() {
    if (_token == null || _token!.isEmpty) {
      throw YandexDiskApiError(YandexDiskApiErrorType.unauthorized);
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'OAuth $_token',
    };
  }

  static const _requestTimeout = Duration(seconds: 15);

  Future<DiskInfo> fetchDiskInfo() async {
    final uri = Uri.parse(_baseUrl);
    final response = await http
        .get(uri, headers: _headers())
        .timeout(_requestTimeout);

    if (response.statusCode < 200 || response.statusCode > 299) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.invalidResponse,
        'Status code: ${response.statusCode}',
      );
    }

    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return DiskInfo.fromJson(data);
    } catch (e) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.decodingError,
        e.toString(),
      );
    }
  }

  static const _coverFileNames = [
    'cover.jpg',
    'cover.jpeg',
    'cover.png',
    'cover.webp',
    'folder.jpg',
    'folder.jpeg',
    'folder.png',
    'album.jpg',
    'album.jpeg',
    'album.png',
    'artwork.jpg',
    'artwork.png',
    'thumb.jpg',
    'thumb.png',
    'front.jpg',
    'front.png',
  ];

  static const _videoExt = [
    '.m4v',
    '.mp4',
    '.mov',
    '.avi',
    '.mpg',
    '.mpeg',
    '.mkv',
    '.webm',
  ];

  /// Ищет обложку-картинку в [currentPath] и родителях (cover.jpg и т.п.).
  /// Без fallback на preview видео.
  Future<String?> findAlbumArt(
    String trackName,
    String currentPath, {
    int maxParentHops = 2,
  }) async {
    if (!currentPath.startsWith('disk:')) {
      log('Skip cover scan for non-disk path: $currentPath', name: 'cover');
      return null;
    }
    var folder = currentPath;
    final stopAt = 'disk:/$baseFolderYandex';
    for (var hop = 0; hop <= maxParentHops; hop++) {
      // Не сканируем корень программ (disk:/LM) — там только папки без превью.
      if (_normalize(folder) == _normalize(stopAt)) break;

      final found = await _findCoverInFolder(folder, trackName);
      if (found != null) {
        log('Cover found for "$trackName" in $folder', name: 'cover');
        return found;
      }
      final parent = _parentPath(folder);
      if (parent == null || parent == folder) break;
      folder = parent;
    }
    log(
      'Cover NOT found for "$trackName" starting at $currentPath',
      name: 'cover',
    );
    return null;
  }

  Future<String?> _findCoverInFolder(
    String folderPath,
    String trackName,
  ) async {
    try {
      final files = await fetchFiles(path: folderPath);
      final names = files.map((f) => f.name).toList();
      log(
        'Scan covers in $folderPath (${files.length} items): '
        '${names.take(12).join(", ")}${names.length > 12 ? "…" : ""}',
        name: 'cover',
      );

      final trackBase = trackName.toLowerCase().replaceAll(
        RegExp(r'\.(mp3|m4a|flac|wav|aac|ogg)$'),
        '',
      );
      final candidates = <String>[
        ..._coverFileNames,
        '$trackBase.jpg',
        '$trackBase.jpeg',
        '$trackBase.png',
      ];

      // 1) Явные файлы обложки.
      for (final coverName in candidates) {
        for (final file in files) {
          if (file.name.toLowerCase() == coverName.toLowerCase() &&
              file.type != 'dir') {
            if (file.preview != null && file.preview!.isNotEmpty) {
              return file.preview;
            }
            final coverUrl = await getDownloadUrl(path: file.path);
            return coverUrl.toString();
          }
        }
      }

      // 2) Любое изображение (jpg/png…) — без fallback на видео.
      for (final file in files) {
        final n = file.name.toLowerCase();
        if (file.type != 'dir' &&
            (n.endsWith('.jpg') ||
                n.endsWith('.jpeg') ||
                n.endsWith('.png') ||
                n.endsWith('.webp'))) {
          if (file.preview != null && file.preview!.isNotEmpty) {
            return file.preview;
          }
          final coverUrl = await getDownloadUrl(path: file.path);
          return coverUrl.toString();
        }
      }
    } catch (e, st) {
      log(
        'Cover scan error in $folderPath: $e',
        name: 'cover',
        error: e,
        stackTrace: st,
      );
      debugPrint('Ошибка поиска обложки: $e');
    }
    return null;
  }

  String _normalize(String path) {
    if (path.endsWith('/') && path.length > 1) {
      return path.substring(0, path.length - 1);
    }
    return path;
  }

  String? _parentPath(String path) {
    final normalized = _normalize(path);
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return null;
    final parent = normalized.substring(0, idx);
    if (parent == 'disk:' || parent.isEmpty) return null;
    return parent;
  }

  Future<List<DiskResource>> fetchFiles({String path = 'disk:/'}) {
    final cacheKey = _normalize(path);
    final pending = _listInFlight[cacheKey];
    if (pending != null) return pending;

    final future = _fetchFilesFresh(path);
    _listInFlight[cacheKey] = future;
    future.whenComplete(() {
      if (identical(_listInFlight[cacheKey], future)) {
        _listInFlight.remove(cacheKey);
      }
    }).ignore();
    return future;
  }

  Future<List<DiskResource>> _fetchFilesFresh(String path) async {
    final uri = _resourcesUri({
      'path': path,
      'limit': '200',
      'preview_size': 'XL',
    });

    return CloudRequestRetry.run(
      action: () async {
        final response = await http
            .get(uri, headers: _headers())
            .timeout(_requestTimeout);

        if (response.statusCode == 404) {
          throw YandexDiskApiError(
            YandexDiskApiErrorType.notFound,
            'Status code: 404',
          );
        }
        if (response.statusCode == 429 || response.statusCode >= 500) {
          throw YandexDiskApiError(
            YandexDiskApiErrorType.requestFailed,
            'Status code: ${response.statusCode}',
          );
        }
        if (response.statusCode < 200 || response.statusCode > 299) {
          throw YandexDiskApiError(
            response.statusCode == 401 || response.statusCode == 403
                ? YandexDiskApiErrorType.unauthorized
                : YandexDiskApiErrorType.invalidResponse,
            'Status code: ${response.statusCode}',
          );
        }

        try {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          final embedded = data['_embedded'] ?? {};
          final items = embedded['items'] as List<dynamic>? ?? [];
          return items.map((item) => DiskResource.fromJson(item)).toList();
        } catch (e) {
          throw YandexDiskApiError(
            YandexDiskApiErrorType.decodingError,
            e.toString(),
          );
        }
      },
    );
  }

  /// Сброс склейки листинга (после навигации/обновления).
  void invalidateListCache([String? path]) {
    if (path == null) {
      _listInFlight.clear();
      return;
    }
    _listInFlight.remove(_normalize(path));
  }

  Future<Uri> getDirectVideoUrl({required String path}) async {
    return await getDownloadUrl(path: path);
  }

  Uri _resourcesUri(Map<String, String> query, {String suffix = ''}) {
    final encoded = query.entries
        .map((e) {
          final key = Uri.encodeQueryComponent(e.key);
          final value = Uri.encodeQueryComponent(
            e.value,
          ).replaceAll('+', '%20');
          return '$key=$value';
        })
        .join('&');
    return Uri.parse('$_baseUrl/resources$suffix?$encoded');
  }

  Future<Uri> getDownloadUrl({required String path}) async {
    final uri = _resourcesUri({'path': path}, suffix: '/download');
    final response = await http
        .get(uri, headers: _headers())
        .timeout(_requestTimeout);
    if (response.statusCode == 404) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.notFound,
        'Status code: 404',
      );
    }
    if (response.statusCode < 200 || response.statusCode > 299) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.invalidResponse,
        'Status code: ${response.statusCode}',
      );
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final href = data['href'] as String?;
      if (href == null || href.isEmpty) {
        throw YandexDiskApiError(
          YandexDiskApiErrorType.invalidResponse,
          'Empty href',
        );
      }
      return Uri.parse(href);
    } catch (e) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.decodingError,
        e.toString(),
      );
    }
  }
}
