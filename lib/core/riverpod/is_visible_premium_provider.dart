import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/core/riverpod/is_active_downloading.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/feature_access_resolver.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// `true` = полный режим (премиум/оплата/загрузки/подписка обязательна).
/// `false` = review для не РФ при включённой проверке.
final isVisiblePremiumProvider =
    StateNotifierProvider<VisiblePremNotiier, bool>(
      (ref) => VisiblePremNotiier(ref: ref),
    );

class VisiblePremNotiier extends StateNotifier<bool> {
  Ref ref;
  VisiblePremNotiier({required this.ref}) : super(true) {
    init();
  }

  Future<void> init() async {
    final isRu = SharedService.pref.getBool('isRu') ?? true;
    final isExamination =
        SharedService.pref.getBool('isExamination') ?? false;
    final fullAccess = const FeatureAccessResolver().isFullAccess(
      isExamination: isExamination,
      isRu: isRu,
    );
    state = fullAccess;
    Future.microtask(() {
      ref.read(isDownloadingProvider.notifier).update((_) => fullAccess);
    });
  }
}
