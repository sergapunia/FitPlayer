import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

class PathService {
  static final List<String> rootPrefixes = [
    '/data/user/0/com.example.fitplayer_flutter/app_flutter/downloads/',
    'disk:/$baseFolderYandex/',
  ];

  static String extractRelativeFolderPath(String fullPath) {
    String relativePath = fullPath;
    for (var prefix in rootPrefixes) {
      if (fullPath.startsWith(prefix)) {
        relativePath = fullPath.substring(prefix.length);
        break;
      }
    }
    String dirPath = p.dirname(relativePath);
    dirPath = dirPath.trimLeft().replaceFirst(RegExp(r'^/+'), '');
    return dirPath;
  }

  static String nameWithoutExtension(String fileName) {
    int dotIndex = fileName.lastIndexOf('.');
    if (dotIndex == -1) return fileName;
    return fileName.substring(0, dotIndex);
  }
}
