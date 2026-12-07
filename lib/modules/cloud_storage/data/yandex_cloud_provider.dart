import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';

class YandexCloudProvider implements CloudStorageProvider {
  final YandexDiskAPI _api;
  final CloudPathMapper _mapper;

  YandexCloudProvider({
    YandexDiskAPI? api,
    CloudPathMapper? mapper,
  })  : _api = api ?? YandexDiskAPI.shared,
        _mapper = mapper ?? const CloudPathMapper();

  @override
  CloudProviderType get type => CloudProviderType.yandex;

  void configure(String token) => _api.configure(token);

  Map<String, String>? get previewHeaders => _api.previewHeaders;

  @override
  Future<bool> isAvailable() async {
    final headers = _api.previewHeaders;
    return headers != null && headers.isNotEmpty;
  }

  @override
  Future<DiskInfo> fetchDiskInfo() => _api.fetchDiskInfo();

  @override
  Future<List<DiskResource>> fetchFiles({required String canonicalPath}) {
    return _api.fetchFiles(path: _mapper.toYandexPath(canonicalPath));
  }

  @override
  Future<Uri> getDownloadUrl({required String canonicalPath}) {
    return _api.getDownloadUrl(path: _mapper.toYandexPath(canonicalPath));
  }

  @override
  Future<Uri> getDirectVideoUrl({required String canonicalPath}) {
    return _api.getDirectVideoUrl(path: _mapper.toYandexPath(canonicalPath));
  }

  @override
  Future<String?> findAlbumArt(String trackName, String canonicalFolderPath) {
    return _api.findAlbumArt(
      trackName,
      _mapper.toYandexPath(canonicalFolderPath),
    );
  }

  @override
  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String canonicalPath,
  }) {
    return _api.enrichWithFolderCovers(
      files: files,
      currentPath: _mapper.toYandexPath(canonicalPath),
    );
  }

  @override
  void invalidateListCache([String? canonicalPath]) {
    _api.invalidateListCache(
      canonicalPath != null ? _mapper.toYandexPath(canonicalPath) : null,
    );
  }
}
