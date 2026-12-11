import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/feature_access_resolver.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Полный режим (загрузки/оплата). Не «идёт ли сейчас скачивание».
final isDownloadingProvider = StateProvider<bool>((ref) {
  final isRu = SharedService.pref.getBool('isRu') ?? true;
  final isExamination = SharedService.pref.getBool('isExamination') ?? false;
  return const FeatureAccessResolver().isFullAccess(
    isExamination: isExamination,
    isRu: isRu,
  );
});
