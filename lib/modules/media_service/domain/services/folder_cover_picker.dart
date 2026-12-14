import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

class FolderCoverPicker {
  const FolderCoverPicker();

  static const imageExt = ['.jpg', '.jpeg', '.png', '.webp'];
  static const namedCoverFiles = [
    'cover.jpg',
    'cover.jpeg',
    'cover.png',
    'cover.webp',
    'folder.jpg',
    'folder.jpeg',
    'folder.png',
    'preview.jpg',
    'preview.jpeg',
    'preview.png',
    'thumb.jpg',
    'thumb.png',
    'album.jpg',
    'album.jpeg',
    'album.png',
  ];
  static const videoExt = [
    '.m4v',
    '.mp4',
    '.mov',
    '.avi',
    '.mpg',
    '.mpeg',
    '.mkv',
    '.webm',
  ];

  bool isImageFileName(String name) {
    final n = name.toLowerCase();
    return imageExt.any(n.endsWith);
  }

  bool isVideoFileName(String name) {
    final n = name.toLowerCase();
    return videoExt.any(n.endsWith);
  }

  String? pickPreviewUrl(List<DiskResource> files) {
    String? master;
    String? video;
    String? image;
    String? other;

    for (final file in files) {
      if (file.type == 'dir') continue;
      final n = file.name.toLowerCase();
      final preview = file.preview;
      final hasPreview = preview != null && preview.isNotEmpty;

      if (isImageFileName(n) && hasPreview) {
        image ??= preview;
      }
      if (!hasPreview) continue;

      if (n.contains('masterclass') || n.contains('master')) {
        master ??= preview;
      } else if (isVideoFileName(n)) {
        video ??= preview;
      } else {
        other ??= preview;
      }
    }

    return master ?? video ?? image ?? other;
  }

  DiskResource? pickImageFile(List<DiskResource> files) {
    DiskResource? named;
    DiskResource? any;
    for (final file in files) {
      if (file.type == 'dir') continue;
      if (!isImageFileName(file.name)) continue;
      final n = file.name.toLowerCase();
      if (namedCoverFiles.contains(n)) {
        named ??= file;
      } else {
        any ??= file;
      }
    }
    return named ?? any;
  }

  List<DiskResource> childDirsToProbe(
    List<DiskResource> files, {
    int limit = 8,
    bool Function(String name)? skipDir,
  }) {
    final dirs = files.where((f) => f.type == 'dir').toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final result = <DiskResource>[];
    for (final dir in dirs) {
      if (skipDir != null && skipDir(dir.name)) continue;
      result.add(dir);
      if (result.length >= limit) break;
    }
    return result;
  }
}
