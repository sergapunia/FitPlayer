import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

/// Локальный файл из downloads → канонический disk-путь для обложек.
class LocalCoverPathService {
  const LocalCoverPathService();

  String? toDiskPath({
    required String localPath,
    required String downloadsBase,
  }) {
    final relative = p.relative(localPath, from: downloadsBase).replaceAll(
          '\\',
          '/',
        );
    if (relative.isEmpty || relative == '.' || relative.startsWith('..')) {
      return null;
    }
    return 'disk:/$baseFolderYandex/$relative';
  }
}
