import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

class MailCloudItem {
  final String name;
  final String path;
  final bool isDir;
  final int size;
  final DateTime modified;
  final String? previewUrl;

  const MailCloudItem({
    required this.name,
    required this.path,
    required this.isDir,
    required this.size,
    required this.modified,
    this.previewUrl,
  });

  DiskResource toDiskResource() {
    return DiskResource(
      name: name,
      path: path,
      type: isDir ? 'dir' : 'file',
      size: size,
      modified: modified,
      preview: previewUrl,
    );
  }
}
