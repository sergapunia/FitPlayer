import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_source_switch_access.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final canSelectCloudSourceProvider = Provider<bool>((ref) {
  return const CloudSourceSwitchAccess().canSelect(
    isDebug: kDebugMode,
    isAdmin: ref.watch(premiumProvider).isAdmin,
  );
});
