// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/init_payment_ui_result.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/core/di/app_container.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/payment_api_repo.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/pending_payment_store.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/subscription_status_service.dart';
import 'package:fitplayer_flutter/modules/payment/domain/use_case/confirm_payment_use_case.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final currentItemSubscription = StateProvider<PremiumItem?>((ref) => null);

final paymentTinkofProvider =
    StateNotifierProvider<PaymentTinkNotif, PaymentTinkofState>(
      (ref) => PaymentTinkNotif(
        ref: ref,
        api: ref.watch(paymentApiRepoProvider),
        confirm: ref.watch(confirmPaymentUseCaseProvider),
      ),
    );

class PaymentTinkNotif extends StateNotifier<PaymentTinkofState> {
  Ref ref;
  final PaymentApiRepo? _apiOverride;
  final ConfirmPaymentUseCase? _confirmOverride;
  final SubscriptionStatusService _status = const SubscriptionStatusService();
  bool _confirmInFlight = false;
  bool _resultDialogPending = false;

  late final PaymentApiRepo _api = _apiOverride ?? PaymentApiRepo();
  late final ConfirmPaymentUseCase _confirm =
      _confirmOverride ?? ConfirmPaymentUseCase(api: _apiOverride);

  bool takeResultDialogPending() {
    final pending = _resultDialogPending;
    _resultDialogPending = false;
    return pending;
  }

  PaymentTinkNotif({
    required this.ref,
    PaymentApiRepo? api,
    ConfirmPaymentUseCase? confirm,
  })  : _apiOverride = api,
        _confirmOverride = confirm,
        super(
          PaymentTinkofState(
            payData: null,
            currentPayStatus: null,
            isLoad: false,
          ),
        );


  Future<InitPaymentUiResult> initPayment(PremiumItem item) async {
    final userId = ref.read(uidUserFirebase);
    if (userId == null) {
      return const InitPaymentUiResult.notAuthorized();
    }

    ref.read(currentItemSubscription.notifier).state = item;
    final initResult = await _api.initPayment(
      userId: userId,
      subscriptionId: item.id,
      email: ref.read(userDataProvider)?.email,
    );
    final payData = initResult.payData;
    state = state.copyWith(payData: payData, currentPayStatus: null);
    if (payData != null &&
        payData.success == true &&
        payData.paymentId.isNotEmpty) {
      await PendingPaymentStore.save(payData);
    }
    return resolvePayDataUi(payData);
  }

  InitPaymentUiResult resolvePayDataUi(PaymentDataModel? pay) {
    if (pay == null || pay.success != true) {
      final code = pay?.errorCode ?? '';
      final message = _paymentErrorMessage(code);
      return InitPaymentUiResult.paymentError(message);
    }
    if (pay.paymentURL.isEmpty) {
      return const InitPaymentUiResult.missingUrl();
    }
    return InitPaymentUiResult.openWebView(pay.paymentURL);
  }

  String _paymentErrorMessage(String code) {
    switch (code) {
      case 'TINKOFF_NETWORK':
        return 'Платёжный шлюз недоступен (сеть/SSL на сервере). '
            'Отключите VPN на сервере API или повторите позже.';
      case 'TINKOFF_TIMEOUT':
        return 'Таймаут ответа платёжного шлюза. Попробуйте ещё раз.';
      case 'INTERNAL_ERROR':
        return 'Ошибка сервера оплаты. Попробуйте через минуту или напишите в поддержку.';
      case '':
        return 'Ошибка создания платежа';
      default:
        return 'Ошибка создания платежа: $code';
    }
  }


  Future<bool> resumePendingPaymentIfNeeded() async {
    await _waitConfirmIdle();

    final pending = PendingPaymentStore.readAll();
    if (pending.isEmpty) {
      return _resultDialogPending;
    }

    if (state.currentPayStatus?.status == 'CONFIRMED') {
      final confirmedId = state.payData?.paymentId;
      if (confirmedId != null && confirmedId.isNotEmpty) {
        await PendingPaymentStore.remove(confirmedId);
      }
      return _resultDialogPending;
    }

    for (final payData in pending) {
      if (payData.paymentId.isEmpty) continue;
      state = state.copyWith(payData: payData, currentPayStatus: null);
      log('Resume pending payment confirm: ${payData.paymentId}');
      await chekCurrentPayment(maxAttempts: 2);
      if (state.currentPayStatus?.status == 'CONFIRMED') {
        return true;
      }
    }
    return _resultDialogPending;
  }

  Future<void> _waitConfirmIdle() async {
    final started = DateTime.now();
    while (_confirmInFlight || state.isLoad) {
      if (DateTime.now().difference(started) > const Duration(seconds: 30)) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }

  Future<void> chekCurrentPayment({
    int attempt = 0,
    int maxAttempts = ConfirmPaymentUseCase.maxAttempts,
  }) async {
    final userId = ref.read(uidUserFirebase);
    var payData = state.payData ?? PendingPaymentStore.read();
    if (payData == null || userId == null) return;

    if (state.payData == null) {
      state = state.copyWith(payData: payData);
    }

    if (attempt == 0) {
      if (_confirmInFlight) return;
      _confirmInFlight = true;
      state = state.copyWith(isLoad: true);
    }

    try {
      final outcome = await _confirm.step(
        userId: userId,
        payData: payData,
        attempt: attempt,
        maxAttempts: maxAttempts,
      );

      switch (outcome.phase) {
        case ConfirmPaymentPhase.pending:
          await Future.delayed(ConfirmPaymentUseCase.retryDelay);
          await chekCurrentPayment(
            attempt: outcome.nextAttempt,
            maxAttempts: maxAttempts,
          );
          return;
        case ConfirmPaymentPhase.timeout:
          state = state.copyWith(
            isLoad: false,
            currentPayStatus: outcome.status,
          );
          return;
        case ConfirmPaymentPhase.finished:
          final status = outcome.status;
          final result = outcome.result;
          final wasConfirmed = state.currentPayStatus?.status == 'CONFIRMED';
          state = state.copyWith(currentPayStatus: status, isLoad: false);
          final statusName = status?.status ?? '';
          if (statusName == 'CONFIRMED') {
            await PendingPaymentStore.remove(payData.paymentId);
            if (!wasConfirmed) {
              _resultDialogPending = true;
            }
          } else if (statusName.isNotEmpty &&
              !ConfirmPaymentUseCase.isPendingStatus(statusName) &&
              statusName != 'FAILED') {
            await PendingPaymentStore.remove(payData.paymentId);
          }
          if (status?.status == 'CONFIRMED' &&
              result != null &&
              result.subscriptionApplied) {
            if (result.subscription != null) {
              final current = ref.read(userDataProvider);
              if (current != null) {
                ref.read(userDataProvider.notifier).update(
                  (_) => current.copyWith(subscription: result.subscription),
                );
              }
            }
            await _reloadUserAfterServerUpdate();
          }
          return;
      }
    } finally {
      if (!state.isLoad) {
        _confirmInFlight = false;
      }
    }
  }

  Future<void> canselSubscription() async {
    final userId = ref.read(uidUserFirebase);
    if (userId == null) return;

    final result = await _api.cancelSubscription(userId: userId);
    if (!result.success) {
      log('Cancel subscription failed: ${result.message}');
      return;
    }
    await _reloadUserAfterServerUpdate();
  }

  Future<void> _reloadUserAfterServerUpdate() async {
    final userId = ref.read(uidUserFirebase);
    if (userId == null) return;
    final UserModel? updated = await AuthRepo.userExist('Users', userId);
    ref.read(userDataProvider.notifier).update((_) => updated);
    await ref.read(premiumProvider.notifier).init();
  }

  int daysRemainingSubscription() {
    return _status.daysRemainingFromEnd(
      ref.read(userDataProvider)?.subscription?.dateEnd,
    );
  }

  int allDaysInSubscription() {
    return _status.allDaysInSubscription(
      ref.read(userDataProvider)?.subscription,
    );
  }

  int? remainingAmount() {
    return ref.read(premiumProvider.notifier).calculateRemainingAmountForCancel();
  }
}

class PaymentTinkofState {
  final PaymentDataModel? payData;
  final StatusPayModel? currentPayStatus;
  final bool isLoad;

  PaymentTinkofState({
    required this.payData,
    required this.currentPayStatus,
    required this.isLoad,
  });

  static const Object _unset = Object();

  PaymentTinkofState copyWith({
    Object? payData = _unset,
    Object? currentPayStatus = _unset,
    bool? isLoad,
  }) {
    return PaymentTinkofState(
      isLoad: isLoad ?? this.isLoad,
      payData: identical(payData, _unset)
          ? this.payData
          : payData as PaymentDataModel?,
      currentPayStatus: identical(currentPayStatus, _unset)
          ? this.currentPayStatus
          : currentPayStatus as StatusPayModel?,
    );
  }

  @override
  String toString() {
    return 'paymentData: $payData, currentPayStatus: $currentPayStatus, isLoad: $isLoad';
  }
}
