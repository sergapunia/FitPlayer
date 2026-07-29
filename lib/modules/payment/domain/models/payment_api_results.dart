import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';

class ServerTraceLog {
  final String level;
  final String step;
  final String message;
  final int timestampMs;
  final Map<String, dynamic>? data;

  const ServerTraceLog({
    required this.level,
    required this.step,
    required this.message,
    required this.timestampMs,
    this.data,
  });

  factory ServerTraceLog.fromMap(Map<String, dynamic> map) {
    return ServerTraceLog(
      level: map['level']?.toString() ?? 'info',
      step: map['step']?.toString() ?? '',
      message: map['message']?.toString() ?? '',
      timestampMs: (map['timestampMs'] as num?)?.toInt() ?? 0,
      data: map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : null,
    );
  }

  @override
  String toString() =>
      '[$level] $step: $message${data != null ? ' | $data' : ''}';
}

class CancelSubscriptionResult {
  final bool success;
  final int refundAmount;
  final String message;
  final String errorCode;
  final List<ServerTraceLog> logs;
  final Map<String, dynamic> details;

  const CancelSubscriptionResult({
    required this.success,
    required this.refundAmount,
    required this.message,
    this.errorCode = '',
    this.logs = const [],
    this.details = const {},
  });
}

class SubscriptionSyncResult {
  final bool active;
  final bool expiredAndCleared;
  final bool renewed;
  final bool autoRenew;
  final int remainingMs;
  final int refundAmount;
  final SubscriptionUserModel? subscription;
  final String message;
  final String errorCode;
  final List<ServerTraceLog> logs;
  final Map<String, dynamic> details;

  const SubscriptionSyncResult({
    required this.active,
    required this.expiredAndCleared,
    required this.renewed,
    required this.autoRenew,
    required this.remainingMs,
    required this.refundAmount,
    required this.subscription,
    required this.message,
    this.errorCode = '',
    this.logs = const [],
    this.details = const {},
  });
}

class ConfirmPaymentResult {
  final StatusPayModel status;
  final bool subscriptionApplied;
  final SubscriptionUserModel? subscription;
  final List<ServerTraceLog> logs;
  final Map<String, dynamic> details;

  const ConfirmPaymentResult({
    required this.status,
    required this.subscriptionApplied,
    required this.subscription,
    this.logs = const [],
    this.details = const {},
  });
}

class InitPaymentResult {
  final PaymentDataModel? payData;
  final List<ServerTraceLog> logs;
  final Map<String, dynamic> details;

  const InitPaymentResult({
    required this.payData,
    this.logs = const [],
    this.details = const {},
  });
}
