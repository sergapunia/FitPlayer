import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_cover_picker.dart';

/// Результат поиска обложки папки: URL и откуда он взят.
class FolderCoverResolution {
  final String? url;
  final String source;

  const FolderCoverResolution({this.url, required this.source});

  bool get hasImage => url != null && url!.isNotEmpty;
}

/// Чистый резолв превью папки по листингу — без сети и диска.
class FolderCoverResolver {
  const FolderCoverResolver({this.picker = const FolderCoverPicker()});

  final FolderCoverPicker picker;

  FolderCoverResolution resolve({
    required List<DiskResource> files,
    Map<String, List<DiskResource>> childListings = const {},
    String? Function(DiskResource image)? imageUrlOf,
  }) {
    final direct = picker.pickPreviewUrl(files);
    if (direct != null && direct.isNotEmpty) {
      return FolderCoverResolution(url: direct, source: 'files');
    }

    final image = picker.pickImageFile(files);
    final imageUrl = _urlOfImage(image, imageUrlOf);
    if (imageUrl != null) {
      return FolderCoverResolution(url: imageUrl, source: 'image');
    }

    final children = picker.childDirsToProbe(
      files,
      skipDir: CoverArtCache.isMusicFolderName,
    );
    for (final child in children) {
      final key = _normalize(child.path);
      final childFiles = childListings[key] ??
          childListings[child.path] ??
          childListings[_normalize(child.path)] ??
          const <DiskResource>[];
      if (childFiles.isEmpty) continue;
      final childPreview = picker.pickPreviewUrl(childFiles);
      if (childPreview != null && childPreview.isNotEmpty) {
        return FolderCoverResolution(url: childPreview, source: 'child');
      }
      final childImage = picker.pickImageFile(childFiles);
      final childImageUrl = _urlOfImage(childImage, imageUrlOf);
      if (childImageUrl != null) {
        return FolderCoverResolution(url: childImageUrl, source: 'child-image');
      }
    }

    return const FolderCoverResolution(source: 'none');
  }

  String? _urlOfImage(
    DiskResource? image,
    String? Function(DiskResource image)? imageUrlOf,
  ) {
    if (image == null) return null;
    if (image.preview != null && image.preview!.isNotEmpty) {
      return image.preview;
    }
    return imageUrlOf?.call(image);
  }

  String _normalize(String path) {
    return path.endsWith('/') ? path.substring(0, path.length - 1) : path;
  }
}
