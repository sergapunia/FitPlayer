import 'package:fitplayer_flutter/core/domain/services/cloud_path_whitespace.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

class YandexPathMapper {
  const YandexPathMapper();

  String get prefix => 'disk:/$baseFolderYandex/';

  String get _prefixNoSlash => 'disk:/$baseFolderYandex';

  String toRelativePath(String yandexPath) {
    final cleaned = preserveCloudPath(yandexPath);
    if (cleaned.startsWith(prefix)) {
      return cleaned.substring(prefix.length);
    }
    if (cleaned == _prefixNoSlash || cleaned == '$_prefixNoSlash/') {
      return '';
    }
    if (cleaned.startsWith('$_prefixNoSlash/')) {
      return cleaned.substring(_prefixNoSlash.length + 1);
    }
    return cleaned;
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
