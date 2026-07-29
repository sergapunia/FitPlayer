import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

/// Фильтрация и имена папок при обходе Yandex Disk.
class YandexDiscBrowseService {
  const YandexDiscBrowseService();

  List<DiskResource> filterFiles({
    required List<DiskResource> list,
    required String currentPath,
    required String defaultPath,
    required String baseFolder,
  }) {
    return list.where((file) {
      if (currentPath.startsWith(defaultPath)) {
        return true;
      }
      return file.name == baseFolder && file.type == 'dir';
    }).toList();
  }

  String folderName({
    required String currentPath,
    required String defaultPath,
    required String baseFolder,
  }) {
    if (currentPath == defaultPath) {
      return baseFolder;
    }
    final pathParts = currentPath.split('/');
    final cleanParts = pathParts
        .where(
          (part) =>
              part.isNotEmpty && part != 'disk:' && part != baseFolder,
        )
        .toList();
    if (cleanParts.isEmpty) {
      return baseFolder;
    }
    return cleanParts.last;
  }

  bool canOpenFolder({
    required DiskResource folder,
    required String defaultPath,
    required String baseFolder,
  }) {
    return folder.path.startsWith(defaultPath) || folder.name == baseFolder;
  }
}
