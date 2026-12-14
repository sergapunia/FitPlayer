import 'package:fitplayer_flutter/core/domain/services/cloud_path_whitespace.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_config.dart';

class CloudPathMapper {
  const CloudPathMapper();

  String get canonicalRoot => 'disk:/$baseFolderYandex/';

  String toYandexPath(String canonicalPath) {
    final cleaned = preserveCloudPath(canonicalPath);
    if (cleaned.isEmpty) return canonicalRoot;
    if (cleaned.startsWith('disk:')) return cleaned;
    final clean = cleaned.replaceAll(RegExp(r'^/+'), '');
    return 'disk:/$clean';
  }

  String toMailCloudPath(String canonicalPath) {
    final cleaned = preserveCloudPath(canonicalPath);
    final root = _normalizeSlashPath(MailCloudConfig.rootPath);

    String relative;
    if (cleaned.startsWith('disk:/')) {
      relative = cleaned.substring('disk:/'.length);
    } else if (cleaned.startsWith('disk:')) {
      relative = cleaned.substring('disk:'.length);
    } else {
      relative = cleaned;
    }

    relative = relative.replaceAll(RegExp(r'^/+'), '');
    relative = relative.replaceAll(RegExp(r'/+$'), '');

    if (relative.isEmpty) return root;
    if (root == '/') return '/$relative';
    return '$root/$relative';
  }

  String fromMailCloudPath(
    String mailCloudPath, {
    bool isDirectory = false,
  }) {
    final normalized = _normalizeSlashPath(mailCloudPath);
    final root = _normalizeSlashPath(MailCloudConfig.rootPath);

    String relative;
    if (root != '/' && normalized == root) {
      relative = '';
    } else if (root != '/' && normalized.startsWith('$root/')) {
      relative = normalized.substring(root.length + 1);
    } else {
      relative = normalized.replaceAll(RegExp(r'^/+'), '');
    }

    relative = relative.replaceAll(RegExp(r'/+$'), '');
    if (relative.isEmpty) return canonicalRoot;

    if (relative == baseFolderYandex) return canonicalRoot;
    if (!relative.startsWith('$baseFolderYandex/')) {
      relative = '$baseFolderYandex/$relative';
    }

    final path = 'disk:/$relative';
    if (isDirectory && !path.endsWith('/')) return '$path/';
    return path;
  }

  String ensureDirectoryPath(String canonicalPath) {
    final cleaned = preserveCloudPath(canonicalPath);
    if (cleaned.isEmpty) return canonicalRoot;
    if (cleaned.endsWith('/')) return cleaned;
    return '$cleaned/';
  }

  bool isYandexUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('yandex.net') ||
        lower.contains('yandex.ru') ||
        lower.contains('yadi.sk');
  }

  bool isMailCloudUrl(String url) {
    return url.toLowerCase().contains(MailCloudConfig.webDavHost);
  }

  String _normalizeSlashPath(String path) {
    final cleaned = preserveCloudPath(path);
    if (cleaned.isEmpty || cleaned == '/') return '/';
    var res = cleaned.startsWith('/') ? cleaned : '/$cleaned';
    if (res.length > 1 && res.endsWith('/')) {
      res = res.substring(0, res.length - 1);
    }
    return res;
  }
}
