import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

class PathService {
  static List<String> get rootPrefixes => [
        'disk:/$baseFolderYandex/',
      ];

  static String extractRelativeFolderPath(String fullPath) {
    var relativePath = _stripRoot(fullPath);
    var dirPath = p.dirname(relativePath);
    dirPath = dirPath.trimLeft().replaceFirst(RegExp(r'^/+'), '');
    if (dirPath == '.' || dirPath == './') return '';
    return dirPath;
  }

  static String _stripRoot(String fullPath) {
    final normalized = fullPath.replaceAll('\\', '/');
    for (final prefix in rootPrefixes) {
      if (normalized.startsWith(prefix)) {
        return normalized.substring(prefix.length);
      }
    }
    const marker = '/downloads/';
    final idx = normalized.indexOf(marker);
    if (idx >= 0) {
      return normalized.substring(idx + marker.length);
    }
    return normalized;
  }

  static String nameWithoutExtension(String fileName) {
    int dotIndex = fileName.lastIndexOf('.');
    if (dotIndex == -1) return fileName;
    return fileName.substring(0, dotIndex);
  }
}
