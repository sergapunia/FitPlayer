import 'package:fitplayer_flutter/core/domain/services/cloud_path_whitespace.dart';

class MailCloudBrowseService {
  const MailCloudBrowseService();

  String normalizePath(String path) {
    final cleaned = preserveCloudPath(path);
    if (cleaned.isEmpty || cleaned == '/') return '/';
    var result = cleaned.startsWith('/') ? cleaned : '/$cleaned';
    while (result.length > 1 && result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  String? parentPath(String path) {
    final normalized = normalizePath(path);
    if (normalized == '/') return null;
    final lastSlash = normalized.lastIndexOf('/');
    if (lastSlash <= 0) return '/';
    return normalized.substring(0, lastSlash);
  }

  String fileName(String path) {
    final normalized = normalizePath(path);
    if (normalized == '/') return '/';
    final lastSlash = normalized.lastIndexOf('/');
    return normalized.substring(lastSlash + 1);
  }
}
