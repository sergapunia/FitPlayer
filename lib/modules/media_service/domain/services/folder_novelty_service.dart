import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';

/// Запоминает максимальный номер выпуска по группе (BODYBALANCE и т.п.)
/// и помечает папки с большим номером как «Новое» до следующего захода.
class FolderNoveltyService {
  FolderNoveltyService._();

  static const _prefsPrefix = 'folder_max_num_';

  /// `disk:/LM/BODYBALANCE/...` → `BODYBALANCE`
  static String? groupKeyFromDiskPath(String path, String baseFolder) {
    final marker = 'disk:/$baseFolder/';
    if (!path.startsWith(marker)) return null;
    final rest = path.substring(marker.length).replaceAll(RegExp(r'^/+'), '');
    if (rest.isEmpty) return null;
    final segment = rest.split('/').firstWhere(
          (s) => s.trim().isNotEmpty,
          orElse: () => '',
        );
    return segment.isEmpty ? null : segment.trim();
  }

  /// Относительный путь загрузок: `BODYBALANCE` или `BODYBALANCE/foo`.
  static String? groupKeyFromRelative(String relativePath) {
    final cleaned = relativePath.replaceAll('\\', '/').replaceAll(RegExp(r'^/+'), '');
    if (cleaned.isEmpty) return null;
    final segment = cleaned.split('/').firstWhere(
          (s) => s.trim().isNotEmpty,
          orElse: () => '',
        );
    return segment.isEmpty ? null : segment.trim();
  }

  /// Сравнивает с сохранённым max, возвращает path «новых» папок,
  /// затем сохраняет актуальный максимум группы.
  static Set<String> consumeNovelty({
    required String? groupKey,
    required Iterable<({String path, String name})> folders,
  }) {
    if (groupKey == null || groupKey.isEmpty) return {};

    final numbered = <({String path, int number})>[];
    for (final f in folders) {
      final n = FolderNumberService.numberFromName(f.name);
      if (n != null) numbered.add((path: f.path, number: n));
    }
    if (numbered.isEmpty) return {};

    final prefsKey = '$_prefsPrefix$groupKey';
    final savedMax = SharedService.pref.getInt(prefsKey);
    final currentMax = numbered.map((e) => e.number).reduce(
          (a, b) => a > b ? a : b,
        );

    final novel = <String>{};
    if (savedMax != null) {
      for (final item in numbered) {
        if (item.number > savedMax) novel.add(item.path);
      }
    }

    if (savedMax == null || currentMax > savedMax) {
      SharedService.pref.setInt(prefsKey, currentMax);
    }

    return novel;
  }
}
