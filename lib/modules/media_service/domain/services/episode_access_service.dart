import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';

class EpisodeAccessResult {
  final Set<String> lockedPaths;
  final Set<String> novelPaths;

  const EpisodeAccessResult({
    required this.lockedPaths,
    required this.novelPaths,
  });

  static const empty = EpisodeAccessResult(
    lockedPaths: {},
    novelPaths: {},
  );
}

/// Доступ к выпускам программы:
/// — всегда закрыты [lockCount] самых новых (по номеру в имени);
/// — при появлении нового выпуска открывается предыдущий и помечается «Новое»;
/// — если максимальный выпуск не обновлялся [unlockAfter], открываем и последние.
class EpisodeAccessService {
  EpisodeAccessService._();

  static const lockCount = 2;
  static const unlockAfter = Duration(days: 365);

  static const _maxPrefix = 'ep_access_max_';
  static const _maxAtPrefix = 'ep_access_max_at_';
  static const _ceilingPrefix = 'ep_access_ceiling_';

  /// Список выпусков программы: `disk:/LM/BODYPUMP` — да;
  /// корень или содержимое выпуска — нет.
  static bool isProgramEpisodeList(String path, String baseFolder) {
    final marker = 'disk:/$baseFolder/';
    if (!path.startsWith(marker)) return false;
    final rest =
        path.substring(marker.length).replaceAll(RegExp(r'^/+'), '');
    if (rest.isEmpty) return false;
    return !rest.contains('/');
  }

  static EpisodeAccessResult evaluate({
    required String? groupKey,
    required Iterable<({String path, String name})> folders,
    bool bypass = false,
    int lockCount = EpisodeAccessService.lockCount,
    Duration unlockAfter = EpisodeAccessService.unlockAfter,
    DateTime? now,
  }) {
    if (bypass || groupKey == null || groupKey.isEmpty) {
      return EpisodeAccessResult.empty;
    }

    final numbered = <({String path, int number})>[];
    for (final f in folders) {
      final n = FolderNumberService.numberFromName(f.name);
      if (n != null) numbered.add((path: f.path, number: n));
    }
    if (numbered.isEmpty) return EpisodeAccessResult.empty;

    final currentMax = numbered
        .map((e) => e.number)
        .reduce((a, b) => a > b ? a : b);

    final maxKey = '$_maxPrefix$groupKey';
    final maxAtKey = '$_maxAtPrefix$groupKey';
    final ceilingKey = '$_ceilingPrefix$groupKey';

    final prefs = SharedService.pref;
    final savedMax = prefs.getInt(maxKey);
    final savedMaxAt = prefs.getInt(maxAtKey);
    final prevCeiling = prefs.getInt(ceilingKey);

    final clock = now ?? DateTime.now();
    var maxAtMs = savedMaxAt;

    if (savedMax == null || currentMax > savedMax) {
      maxAtMs = clock.millisecondsSinceEpoch;
      prefs.setInt(maxKey, currentMax);
      prefs.setInt(maxAtKey, maxAtMs);
    } else if (currentMax < savedMax) {
      prefs.setInt(maxKey, currentMax);
      maxAtMs ??= clock.millisecondsSinceEpoch;
    }

    final maxAge = maxAtMs == null
        ? Duration.zero
        : clock.difference(DateTime.fromMillisecondsSinceEpoch(maxAtMs));
    final effectiveLock = maxAge >= unlockAfter ? 0 : lockCount;
    final accessibleMax = currentMax - effectiveLock;

    final locked = <String>{};
    final novel = <String>{};
    for (final item in numbered) {
      if (item.number > accessibleMax) {
        locked.add(item.path);
      } else if (prevCeiling != null &&
          item.number > prevCeiling &&
          item.number <= accessibleMax) {
        novel.add(item.path);
      }
    }

    prefs.setInt(ceilingKey, accessibleMax);
    return EpisodeAccessResult(lockedPaths: locked, novelPaths: novel);
  }
}
