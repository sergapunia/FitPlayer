import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/core/riverpod/is_active_downloading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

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
    state = (SharedService.pref.getBool("isRu") ?? true);
    Future.microtask((){
    ref.read(isDownloadingProvider.notifier).update((o)=>state);
    });
  }
}
