import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_config.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_webdav_api.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/services/mail_cloud_browse_service.dart';

class MailCloudRepository {
  static final MailCloudRepository shared = MailCloudRepository._();

  final MailCloudWebDavApi _api;
  final MailCloudBrowseService _browse;

  /// Только склейка параллельных запросов. Список файлов не кэшируем.
  final Map<String, Future<List<DiskResource>>> _listInFlight = {};

  MailCloudRepository._({
    MailCloudWebDavApi? api,
    MailCloudBrowseService? browse,
  })  : _api = api ?? MailCloudWebDavApi(),
        _browse = browse ?? const MailCloudBrowseService();

  bool get isConfigured => _api.isConfigured;

  Map<String, String> get authHeaders => _api.authHeaders;

  Future<DiskInfo> fetchDiskInfo() => _api.fetchDiskInfo();

  Future<List<DiskResource>> fetchFiles({
    String path = MailCloudConfig.rootPath,
    bool forceRefresh = false,
  }) {
    final normalized = _browse.normalizePath(path);
    if (!forceRefresh) {
      final pending = _listInFlight[normalized];
      if (pending != null) return pending;
    }

    final future = () async {
      final items = await _api.listDirectory(normalized);
      return items.map((e) => e.toDiskResource()).toList();
    }();
    _listInFlight[normalized] = future;
    future.whenComplete(() {
      if (identical(_listInFlight[normalized], future)) {
        _listInFlight.remove(normalized);
      }
    }).ignore();
    return future;
  }

  Future<Uri> getDownloadUrl({required String path}) async {
    return _api.buildFileUri(path);
  }

  Future<Uri> getDirectVideoUrl({required String path}) async {
    return _api.buildFileUri(path);
  }

  void invalidateListCache([String? path]) {
    if (path == null) {
      _listInFlight.clear();
      return;
    }
    _listInFlight.remove(_browse.normalizePath(path));
  }

  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String currentPath,
    String? stopAtPath,
  }) async {
    var folderCover = _pickFolderCoverPreview(files);
    if (folderCover == null) {
      final parent = _browse.parentPath(currentPath);
      final root = _browse.normalizePath(stopAtPath ?? MailCloudConfig.rootPath);
      if (parent != null && _browse.normalizePath(parent) != root) {
        try {
          final parentFiles = await fetchFiles(path: parent);
          folderCover = _pickFolderCoverPreview(parentFiles);
        } catch (e) {
          log('MailCloud parent cover lookup failed: $e', name: 'mail_cloud');
        }
      }
    }

    if (folderCover == null) return files;

    return files.map((file) {
      if (file.preview != null && file.preview!.isNotEmpty) return file;
      final n = file.name.toLowerCase();
      if (_audioExt.any(n.endsWith)) return file;
      if (file.type == 'dir' && _isMusicFolderName(file.name)) return file;
      if (file.type == 'dir' ||
          _videoExt.any(n.endsWith) ||
          n.endsWith('.pdf')) {
        return file.copyWith(preview: folderCover);
      }
      return file;
    }).toList();
  }

  Future<String?> findAlbumArt(
    String trackName,
    String currentPath, {
    int maxParentHops = 2,
    String? stopAtPath,
  }) async {
    var folder = _browse.normalizePath(currentPath);
    final root = _browse.normalizePath(stopAtPath ?? MailCloudConfig.rootPath);

    for (var hop = 0; hop <= maxParentHops; hop++) {
      if (folder == root) break;
      final found = await _findCoverInFolder(folder, trackName);
      if (found != null) return found;
      final parent = _browse.parentPath(folder);
      if (parent == null || parent == folder) break;
      folder = parent;
    }
    return null;
  }

  Future<String?> _findCoverInFolder(String folderPath, String trackName) async {
    try {
      final files = await fetchFiles(path: folderPath);
      final trackBase = trackName
          .toLowerCase()
          .replaceAll(RegExp(r'\.(mp3|m4a|flac|wav|aac|ogg)$'), '');
      final candidates = <String>[
        ..._coverFileNames,
        '$trackBase.jpg',
        '$trackBase.jpeg',
        '$trackBase.png',
      ];

      for (final coverName in candidates) {
        for (final file in files) {
          if (file.type != 'dir' &&
              file.name.toLowerCase() == coverName.toLowerCase()) {
            return file.preview ?? _api.buildFileUri(file.path).toString();
          }
        }
      }

      for (final file in files) {
        final n = file.name.toLowerCase();
        if (file.type != 'dir' && _imageExt.any(n.endsWith)) {
          return file.preview ?? _api.buildFileUri(file.path).toString();
        }
      }
    } catch (e) {
      log('MailCloud cover scan error in $folderPath: $e', name: 'mail_cloud');
    }
    return null;
  }

  String? _pickFolderCoverPreview(List<DiskResource> files) {
    String? cover;
    String? other;
    for (final file in files) {
      if (file.preview == null || file.preview!.isEmpty) continue;
      final n = file.name.toLowerCase();
      if (_coverFileNames.contains(n)) {
        cover ??= file.preview;
      } else if (file.type != 'dir') {
        other ??= file.preview;
      }
    }
    return cover ?? other;
  }

  static bool _isMusicFolderName(String name) {
    final n = name.toLowerCase().replaceAll('_', ' ').trim();
    if (n == 'music' || n == 'audio' || n == 'tracks') return true;
    return n.contains('music') || n.endsWith(' audio');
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

  static const _audioExt = ['.mp3', '.m4a', '.flac', '.wav', '.aac', '.ogg'];
  static const _imageExt = ['.jpg', '.jpeg', '.png', '.webp'];
}
