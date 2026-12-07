import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';

abstract class CloudStorageProvider {
  CloudProviderType get type;

  Future<bool> isAvailable();

  Future<DiskInfo> fetchDiskInfo();

  Future<List<DiskResource>> fetchFiles({required String canonicalPath});

  Future<Uri> getDownloadUrl({required String canonicalPath});

  Future<Uri> getDirectVideoUrl({required String canonicalPath});

  Future<String?> findAlbumArt(String trackName, String canonicalFolderPath);

  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String canonicalPath,
  });

  void invalidateListCache([String? canonicalPath]);
}
