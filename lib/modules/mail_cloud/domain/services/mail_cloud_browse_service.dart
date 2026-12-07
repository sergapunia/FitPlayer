class MailCloudBrowseService {
  const MailCloudBrowseService();

  String normalizePath(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty || trimmed == '/') return '/';
    var result = trimmed.startsWith('/') ? trimmed : '/$trimmed';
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
