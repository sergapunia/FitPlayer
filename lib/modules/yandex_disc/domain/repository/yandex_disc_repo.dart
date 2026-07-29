import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';

/// Обёртка над [YandexDiskAPI] для слоя repository.
class YandexDiscRepository {
  final YandexDiskAPI _api;

  YandexDiscRepository({YandexDiskAPI? api})
    : _api = api ?? YandexDiskAPI.shared;

  void configure(String token) => _api.configure(token);

  Future<DiskInfo> fetchDiskInfo() => _api.fetchDiskInfo();

  Future<List<DiskResource>> fetchFiles({String path = 'disk:/'}) =>
      _api.fetchFiles(path: path);

  Future<Uri> getDownloadUrl({required String path}) =>
      _api.getDownloadUrl(path: path);

  Future<String?> findAlbumArt(String trackName, String currentPath) =>
      _api.findAlbumArt(trackName, currentPath);

  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String currentPath,
  }) =>
      _api.enrichWithFolderCovers(files: files, currentPath: currentPath);
}
