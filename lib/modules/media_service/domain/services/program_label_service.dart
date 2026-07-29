import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:path/path.dart' as p;

/// Название тренировочной программы из пути (напр. `BODYATTACK 100`).
class ProgramLabelService {
  ProgramLabelService._();

  static final _genericFolders = {
    'music',
    'video',
    'videos',
    'audio',
    'tracks',
    'pdf',
    'docs',
    'documents',
  };

  /// `disk:/LM/BODYATTACK/BODYATTACK 100/MUSIC/01.mp3` → `BODYATTACK 100`
  static String? fromPath(String path) {
    final relative = _relative(path);
    if (relative.isEmpty) return null;

    var parts = relative
        .split(RegExp(r'[/\\]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (parts.isEmpty) return null;

    // Убираем имя файла.
    final last = parts.last;
    if (last.contains('.') && !_looksLikeProgramFolder(last)) {
      parts = parts.sublist(0, parts.length - 1);
    }
    if (parts.isEmpty) return null;

    // Убираем служебные папки вроде MUSIC.
    while (parts.isNotEmpty &&
        _genericFolders.contains(parts.last.toLowerCase())) {
      parts = parts.sublist(0, parts.length - 1);
    }
    if (parts.isEmpty) return null;

    // Предпочитаем сегмент с номером («BODYATTACK 100»).
    for (var i = parts.length - 1; i >= 0; i--) {
      if (_looksLikeProgramFolder(parts[i])) {
        return parts[i];
      }
    }
    return parts.last;
  }

  static bool _looksLikeProgramFolder(String name) {
    // Есть цифры и не похоже на обычный медиафайл.
    if (!RegExp(r'\d').hasMatch(name)) return false;
    final lower = name.toLowerCase();
    if (lower.endsWith('.mp3') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.mpg') ||
        lower.endsWith('.pdf') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.png')) {
      return false;
    }
    return true;
  }

  static String _relative(String fullPath) {
    for (final prefix in PathService.rootPrefixes) {
      if (fullPath.startsWith(prefix)) {
        return fullPath.substring(prefix.length);
      }
    }
    // Локальный downloads без префикса из PathService.
    final marker = '${p.separator}downloads${p.separator}';
    final idx = fullPath.indexOf(marker);
    if (idx >= 0) {
      return fullPath.substring(idx + marker.length);
    }
    final diskPrefix = 'disk:/$baseFolderYandex/';
    if (fullPath.startsWith(diskPrefix)) {
      return fullPath.substring(diskPrefix.length);
    }
    return fullPath;
  }
}
