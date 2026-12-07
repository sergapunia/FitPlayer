import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/support/domain/services/session_log_share_service.dart';
import 'package:fitplayer_flutter/modules/support/domain/use_case/build_report_payload_use_case.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Кнопка «Отправить отчёт»: сразу открывает share-меню с txt логов сессии.
Future<void> shareSupportReport(BuildContext context, WidgetRef ref) async {
  try {
    final authUser = FirebaseAuth.instance.currentUser;
    final payload = const BuildReportPayloadUseCase().build(
      comment: '',
      telegramRaw: '',
      uid: ref.read(uidUserFirebase),
      authUid: authUser?.uid,
      authEmail: authUser?.email,
      authPhone: authUser?.phoneNumber,
      userData: ref.read(userDataProvider),
      premium: ref.read(premiumProvider),
      logFilePath: '',
    );

    await const SessionLogShareService().share(
      payload: payload,
      sharePositionOrigin: _shareOrigin(context),
    );
  } catch (e, st) {
    appLog(
      'Manual log share failed: $e',
      name: 'support',
      level: 'error',
      error: e,
      stackTrace: st,
    );
  }
}

/// iPad требует точку привязки popover'а share-меню.
Rect? _shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}
