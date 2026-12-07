import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/repository/mail_cloud_repository.dart';

class MailCloudProvider implements CloudStorageProvider {
  final MailCloudRepository _repo;
  final CloudPathMapper _mapper;

  MailCloudProvider({
    MailCloudRepository? repo,
    CloudPathMapper? mapper,
  })  : _repo = repo ?? MailCloudRepository.shared,
        _mapper = mapper ?? const CloudPathMapper();

  @override
  CloudProviderType get type => CloudProviderType.mailCloud;

  Map<String, String> get authHeaders => _repo.authHeaders;

  @override
  Future<bool> isAvailable() async => _repo.isConfigured;

  @override
  Future<DiskInfo> fetchDiskInfo() => _repo.fetchDiskInfo();

  @override
  Future<List<DiskResource>> fetchFiles({required String canonicalPath}) async {
    final raw = await _repo.fetchFiles(
      path: _mapper.toMailCloudPath(canonicalPath),
    );
    return raw
        .map(
          (item) => item.copyWith(
            path: _mapper.fromMailCloudPath(
              item.path,
              isDirectory: item.type == 'dir',
            ),
          ),
        )
        .toList();
  }

  @override
  Future<Uri> getDownloadUrl({required String canonicalPath}) {
    return _repo.getDownloadUrl(path: _mapper.toMailCloudPath(canonicalPath));
  }

  @override
  Future<Uri> getDirectVideoUrl({required String canonicalPath}) {
    return _repo.getDirectVideoUrl(path: _mapper.toMailCloudPath(canonicalPath));
  }

  @override
  Future<String?> findAlbumArt(String trackName, String canonicalFolderPath) {
    return _repo.findAlbumArt(
      trackName,
      _mapper.toMailCloudPath(canonicalFolderPath),
      stopAtPath: _mapper.toMailCloudPath(_mapper.canonicalRoot),
    );
  }

  @override
  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String canonicalPath,
  }) async {
    final mailFiles = files
        .map((f) => f.copyWith(path: _mapper.toMailCloudPath(f.path)))
        .toList();
    final enriched = await _repo.enrichWithFolderCovers(
      files: mailFiles,
      currentPath: _mapper.toMailCloudPath(canonicalPath),
      stopAtPath: _mapper.toMailCloudPath(_mapper.canonicalRoot),
    );
    return enriched
        .map(
          (f) => f.copyWith(
            path: _mapper.fromMailCloudPath(
              f.path,
              isDirectory: f.type == 'dir',
            ),
          ),
        )
        .toList();
  }

  @override
  void invalidateListCache([String? canonicalPath]) {
    _repo.invalidateListCache(
      canonicalPath != null ? _mapper.toMailCloudPath(canonicalPath) : null,
    );
  }
}
