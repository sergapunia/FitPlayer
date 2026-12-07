import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

class YandexPathMapper {
  const YandexPathMapper();

  String get prefix => 'disk:/$baseFolderYandex/';

  String get _prefixNoSlash => 'disk:/$baseFolderYandex';

  String toRelativePath(String yandexPath) {
    final trimmed = yandexPath.trim();
    if (trimmed.startsWith(prefix)) {
      return trimmed.substring(prefix.length);
    }
    if (trimmed == _prefixNoSlash || trimmed == '$_prefixNoSlash/') {
      return '';
    }
    if (trimmed.startsWith('$_prefixNoSlash/')) {
      return trimmed.substring(_prefixNoSlash.length + 1);
    }
    return trimmed;
  }

  String toYandexPath(String relativePath) {
    final normalized = relativePath.replaceAll('\\', '/');
    if (normalized.startsWith('disk:/')) return normalized;
    if (normalized.isEmpty) return 'disk:/$baseFolderYandex/';
    return 'disk:/$baseFolderYandex/$normalized';
  }

  ({String folderRelative, String fileName}) splitFilePath(String yandexPath) {
    final relativePath = toRelativePath(yandexPath);
    final parts = p.split(relativePath);
    final fileName = parts.removeLast();
    final folderPath = p.joinAll(parts);
    return (folderRelative: folderPath, fileName: fileName);
  }
}
