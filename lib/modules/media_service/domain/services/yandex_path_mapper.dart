import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

/// Маппинг путей Yandex Disk → относительный локальный путь.
class YandexPathMapper {
  const YandexPathMapper();

  String get prefix => 'disk:/$baseFolderYandex/';

  /// `disk:/LM/...` → relative path без префикса.
  String toRelativePath(String yandexPath) {
    if (yandexPath.startsWith(prefix)) {
      return yandexPath.substring(prefix.length);
    }
    return yandexPath;
  }

  /// Relative path → `disk:/LM/...`.
  String toYandexPath(String relativePath) {
    final normalized = relativePath.replaceAll('\\', '/');
    if (normalized.startsWith('disk:/')) return normalized;
    if (normalized.isEmpty) return 'disk:/$baseFolderYandex';
    return 'disk:/$baseFolderYandex/$normalized';
  }

  /// Разбивает yandex path на (folderRelative, fileName).
  ({String folderRelative, String fileName}) splitFilePath(String yandexPath) {
    final relativePath = toRelativePath(yandexPath);
    final parts = p.split(relativePath);
    final fileName = parts.removeLast();
    final folderPath = p.joinAll(parts);
    return (folderRelative: folderPath, fileName: fileName);
  }
}
