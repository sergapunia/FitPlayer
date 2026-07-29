import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_api_results.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/payment_api_repo.dart';

enum ConfirmPaymentPhase {
  pending,
  finished,
  timeout,
}

class ConfirmPaymentOutcome {
  final ConfirmPaymentPhase phase;
  final StatusPayModel? status;
  final ConfirmPaymentResult? result;
  final int nextAttempt;

  const ConfirmPaymentOutcome({
    required this.phase,
    this.status,
    this.result,
    this.nextAttempt = 0,
  });
}

/// Один шаг / полный цикл polling подтверждения платежа.
class ConfirmPaymentUseCase {
  final PaymentApiRepo _api;
  static const int maxAttempts = 30;
  static const Duration retryDelay = Duration(seconds: 2);

  ConfirmPaymentUseCase({PaymentApiRepo? api}) : _api = api ?? PaymentApiRepo();

  static bool isPendingStatus(String status) {
    return status == 'AUTHORIZED' ||
        status == 'CONFIRMING' ||
        status == 'NEW' ||
        status == 'FORM_SHOWED' ||
        status.isEmpty;
  }

  StatusPayModel timeoutStatus(PaymentDataModel payData) {
    return StatusPayModel(
      succes: false,
      errorCode: 'TIMEOUT',
      message: 'Не удалось подтвердить платёж',
      terminalKey: '',
      status: 'FAILED',
      paymentId: payData.paymentId,
      orderId: payData.orderId,
      params: const [],
      amount: payData.amount,
    );
  }

  /// Один запрос confirm + решение: pending / finished / timeout.
  Future<ConfirmPaymentOutcome> step({
    required String userId,
    required PaymentDataModel payData,
    required int attempt,
  }) async {
    final result = await _api.confirmPayment(
      userId: userId,
      paymentId: payData.paymentId,
    );

    if (result == null) {
      if (attempt >= maxAttempts) {
        return ConfirmPaymentOutcome(
          phase: ConfirmPaymentPhase.timeout,
          status: timeoutStatus(payData),
        );
      }
      return ConfirmPaymentOutcome(
        phase: ConfirmPaymentPhase.pending,
        nextAttempt: attempt + 1,
      );
    }

    final status = result.status;
    if (isPendingStatus(status.status)) {
      if (attempt >= maxAttempts) {
        return ConfirmPaymentOutcome(
          phase: ConfirmPaymentPhase.finished,
          status: status,
          result: result,
        );
      }
      log('Status pay is pending: ${status.status}');
      return ConfirmPaymentOutcome(
        phase: ConfirmPaymentPhase.pending,
        nextAttempt: attempt + 1,
      );
    }

    log('Current status payment $status');
    return ConfirmPaymentOutcome(
      phase: ConfirmPaymentPhase.finished,
      status: status,
      result: result,
    );
  }

  /// Полный polling до финального статуса (как раньше в notifier).
  Future<ConfirmPaymentOutcome> pollUntilDone({
    required String userId,
    required PaymentDataModel payData,
    int attempt = 0,
  }) async {
    final outcome = await step(
      userId: userId,
      payData: payData,
      attempt: attempt,
    );
    if (outcome.phase == ConfirmPaymentPhase.pending) {
      await Future.delayed(retryDelay);
      return pollUntilDone(
        userId: userId,
        payData: payData,
        attempt: outcome.nextAttempt,
      );
    }
    return outcome;
  }
}
