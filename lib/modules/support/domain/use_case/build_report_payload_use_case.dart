import 'dart:io';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';

class SupportReportPayload {
  final String comment;
  final String telegram;
  final String userId;
  final String email;
  final String phone;
  final String platform;
  final String appVersion;
  final String subscriptionInfo;
  final String logFilePath;

  const SupportReportPayload({
    required this.comment,
    required this.telegram,
    required this.userId,
    required this.email,
    required this.phone,
    required this.platform,
    required this.appVersion,
    required this.subscriptionInfo,
    required this.logFilePath,
  });
}

/// Сборка полей отчёта о проблеме (без HTTP и UI).
class BuildReportPayloadUseCase {
  const BuildReportPayloadUseCase();

  static const String defaultAppVersion = '1.0.3+3';

  String normalizeTelegram(String raw) {
    final telegram = raw.trim();
    if (telegram.isNotEmpty && !telegram.startsWith('@')) {
      return '@$telegram';
    }
    return telegram;
  }

  String subscriptionInfo({
    required UserModel? userData,
    required PremiumState premium,
  }) {
    if (userData?.subscription == null) return 'нет';
    final sub = userData!.subscription!;
    return '${sub.name}, active=${sub.isActive}, '
        'autoRenew=${sub.autoRenew}, '
        'end=${sub.dateEnd}, '
        'premium=${premium.isPremium}';
  }

  SupportReportPayload build({
    required String comment,
    required String telegramRaw,
    required String? uid,
    required String? authUid,
    required String? authEmail,
    required String? authPhone,
    required UserModel? userData,
    required PremiumState premium,
    required String logFilePath,
    String appVersion = defaultAppVersion,
  }) {
    return SupportReportPayload(
      comment: comment.trim(),
      telegram: normalizeTelegram(telegramRaw),
      userId: uid ?? authUid ?? '',
      email: userData?.email ?? authEmail ?? '',
      phone: authPhone ?? '',
      platform: Platform.operatingSystem,
      appVersion: appVersion,
      subscriptionInfo: subscriptionInfo(userData: userData, premium: premium),
      logFilePath: logFilePath,
    );
  }
}
