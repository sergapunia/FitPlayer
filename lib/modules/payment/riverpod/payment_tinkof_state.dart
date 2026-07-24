// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/payment_api_repo.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/webview/domain/use_case/web_view_use_case.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final currentItemSubscription = StateProvider<PremiumItem?>((ref) => null);

final paymentTinkofProvider =
    StateNotifierProvider<PaymentTinkNotif, PaymentTinkofState>(
      (ref) => PaymentTinkNotif(ref: ref),
    );

class PaymentTinkNotif extends StateNotifier<PaymentTinkofState> {
  Ref ref;
  final PaymentApiRepo _api = PaymentApiRepo();

  PaymentTinkNotif({required this.ref})
    : super(
        PaymentTinkofState(
          payData: null,
          currentPayStatus: null,
          isLoad: false,
        ),
      );

  Future<void> initPayment(BuildContext context, PremiumItem item) async {
    final userId = ref.read(uidUserFirebase);
    if (userId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Пользователь не авторизован')));
      return;
    }

    ref.read(currentItemSubscription.notifier).state = item;
    final initResult = await _api.initPayment(
      userId: userId,
      subscriptionId: item.id,
      email: ref.read(userDataProvider)?.email,
    );
    final payData = initResult.payData;
    state = state.copyWith(payData: payData, currentPayStatus: null);
    if (!context.mounted) return;
    openPayData(context);
  }

  void openPayData(BuildContext context) async {
    final pay = state.payData;
    if (pay == null || pay.success != true) {
      final message = (pay?.errorCode.isNotEmpty ?? false)
          ? 'Ошибка создания платежа: ${pay!.errorCode}'
          : 'Ошибка создания платежа';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } else if (pay.paymentURL.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('URL оплаты не найден')));
    } else {
      await WebViewUseCase.toWebViewPage(context, ref, pay.paymentURL);
    }
  }

  Future<void> chekCurrentPayment({int attempt = 0}) async {
    const maxAttempts = 30;
    final userId = ref.read(uidUserFirebase);
    if (state.payData == null || userId == null) return;

    state = state.copyWith(isLoad: true);
    final result = await _api.confirmPayment(
      userId: userId,
      paymentId: state.payData!.paymentId,
    );

    if (result == null) {
      if (attempt >= maxAttempts) {
        state = state.copyWith(
          isLoad: false,
          currentPayStatus: StatusPayModel(
            succes: false,
            errorCode: 'TIMEOUT',
            message: 'Не удалось подтвердить платёж',
            terminalKey: '',
            status: 'FAILED',
            paymentId: state.payData!.paymentId,
            orderId: state.payData!.orderId,
            params: const [],
            amount: state.payData!.amount,
          ),
        );
        return;
      }
      await Future.delayed(const Duration(seconds: 2));
      await chekCurrentPayment(attempt: attempt + 1);
      return;
    }

    final status = result.status;
    if (status.status == 'AUTHORIZED' ||
        status.status == 'CONFIRMING' ||
        status.status == 'NEW' ||
        status.status == 'FORM_SHOWED' ||
        status.status.isEmpty) {
      if (attempt >= maxAttempts) {
        state = state.copyWith(currentPayStatus: status, isLoad: false);
        return;
      }
      log('Status pay is pending: ${status.status}');
      await Future.delayed(const Duration(seconds: 2));
      await chekCurrentPayment(attempt: attempt + 1);
      return;
    }

    log('Current status payment $status');
    state = state.copyWith(currentPayStatus: status, isLoad: false);

    if (status.status == 'CONFIRMED' && result.subscriptionApplied) {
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
    final dataMilsSub = ref.read(userDataProvider)?.subscription?.dateEnd;
    if (dataMilsSub != null) {
      final difference =
          DateTime.fromMillisecondsSinceEpoch(
            dataMilsSub,
          ).difference(DateTime.now()).inDays;
      return difference > 0 ? difference : 0;
    }
    return 0;
  }

  int allDaysInSubscription() {
    final user = ref.read(userDataProvider);
    final milsEnd = user?.subscription?.dateEnd;
    final milsStart = user?.subscription?.dateStart;
    if (milsStart != null && milsEnd != null) {
      return DateTime.fromMillisecondsSinceEpoch(milsEnd)
          .difference(DateTime.fromMillisecondsSinceEpoch(milsStart))
          .inDays;
    }
    return 0;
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

  PaymentTinkofState copyWith({
    PaymentDataModel? payData,
    StatusPayModel? currentPayStatus,
    bool? isLoad,
  }) {
    return PaymentTinkofState(
      isLoad: isLoad ?? this.isLoad,
      payData: payData ?? this.payData,
      currentPayStatus: currentPayStatus ?? this.currentPayStatus,
    );
  }

  @override
  String toString() {
    return 'paymentData: $payData, currentPayStatus: $currentPayStatus, isLoad: $isLoad';
  }
}
