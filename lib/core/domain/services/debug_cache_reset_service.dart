import 'dart:io';

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/embedded_cover_service.dart';
import 'package:flutter/painting.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Полный сброс кэшей каталога и превью для отладки «как на новом устройстве».
class DebugCacheResetService {
  const DebugCacheResetService();

  Future<void> resetAll() async {
    CloudStorageRepository.shared.invalidateListCache();
    CloudStorageRepository.shared.resetFailover();
    await CoverArtCache.instance.clearAll();
    await EmbeddedCoverService.instance.clearAll();
    imageCache.clear();
    imageCache.clearLiveImages();
    await _clearTempMetaFiles();
    log('Debug cache reset completed', name: 'cover');
  }

  Future<void> _clearTempMetaFiles() async {
    try {
      final tmp = await getTemporaryDirectory();
      if (!await tmp.exists()) return;
      await for (final entity in tmp.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith('meta_') || !name.endsWith('.bin')) continue;
        try {
          await entity.delete();
        } catch (_) {}
      }
    } catch (e) {
      log('Temp meta cache clear failed: $e', name: 'cover');
    }
  }
}
