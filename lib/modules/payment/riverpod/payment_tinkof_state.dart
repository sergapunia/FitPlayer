// ignore_for_file: public_member_api_docs, sort_constructors_first

import 'dart:developer';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/tinkof_payment_repo.dart';
import 'package:fitplayer_flutter/modules/webview/domain/use_case/web_view_use_case.dart';

final currentItemSubscription = StateProvider<PremiumItem?>((ref) => null);

final paymentTinkofProvider =
    StateNotifierProvider<PaymentTinkNotif, PaymentTinkofState>(
      (ref) => PaymentTinkNotif(ref: ref),
    );

class PaymentTinkNotif extends StateNotifier<PaymentTinkofState> {
  Ref ref;
  PaymentTinkNotif({required this.ref})
    : super(
        PaymentTinkofState(
          payData: null,
          currentPayStatus: null,
          isLoad: false,
        ),
      );
  Future<void> initPayment(BuildContext context, PremiumItem item) async {
    PaymentDataModel? payData = await TinkofPaymentRepo().createPayment(
      amount: item.amount,
      orderId: Uuid().v4(),
      description: "Подписка на ${item.name}",
      customerKey: null,
      email: ref.read(userDataProvider)!.email,
    );
    state = state.copyWith(payData: payData, currentPayStatus: null);
    openPayData(context);
  }

  void openPayData(BuildContext context) async {
    if (state.payData == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ошибка создания платежа')));
    } else if (state.payData!.paymentURL.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('URL оплаты не найден')));
    } else {
      await WebViewUseCase.toWebViewPage(
        context,
        ref,
        state.payData!.paymentURL,
      );
    }
  }

  Future<void> chekCurrentPayment() async {
    if (state.payData != null && ref.read(currentItemSubscription) != null) {
      state = state.copyWith(isLoad: true);
      StatusPayModel? status = await TinkofPaymentRepo().checkPaymentStatus(
        state.payData!.paymentId,
      );
      if (status == null || status.status == "AUTHORIZED") {
        log("Status pay is null or load...");
        await Future.delayed(Duration(seconds: 2));
        chekCurrentPayment();
      } else {
        log("Current status payment $status");
        state = state.copyWith(currentPayStatus: status, isLoad: false);
        await setStatusSubscriptionToUser();
      }
    }
  }

  Future<void> setStatusSubscriptionToUser() async {
    if (state.currentPayStatus?.status == "CONFIRMED" &&
        ref.read(userDataProvider) != null) {
      DateTime now = DateTime.now();
      PremiumItem itemSub = ref.read(currentItemSubscription)!;

      DateTime oneMonthLater = DateTime(
        now.year,
        now.month,
        now.day + itemSub.durationDays,
        now.hour,
        now.minute,
        now.second,
        now.millisecond,
        now.microsecond,
      );
      int time = oneMonthLater.millisecondsSinceEpoch;
      String id = state.currentPayStatus!.paymentId;
      UserModel updatedUser = await AuthRepo.updateUser(
        ref.read(uidUserFirebase)!,
        ref
            .read(userDataProvider)!
            .copyWith(
              subscription: SubscriptionUserModel(
                idSubscription: itemSub.id,
                idUser: ref.read(uidUserFirebase)!,
                paymentId: id,
                dateStart: DateTime.now().millisecondsSinceEpoch,
                dateEnd: time,
                amount: itemSub.amount.toInt(),
                name: itemSub.name,
              ),
            ),
      );
      ref.read(userDataProvider.notifier).update((o) => updatedUser);
      ref.read(premiumProvider.notifier).init();
    }
  }

  Future<void> canselSubscription() async {
    UserModel? user = ref.read(userDataProvider);
    if (user != null && user.subscription != null) {
      int remaining =
          ref
              .read(premiumProvider.notifier)
              .calculateRemainingAmountForCancel();
      if (remaining > 0) {
        await TinkofPaymentRepo().cancelPayment(
          paymentId: user.subscription!.paymentId,
          amount: remaining,
        );
        UserModel newUserToData = UserModel(
          email: user.email,
          createDate: user.createDate,
          subscription: null,
        );
        await AuthRepo.updateUser(ref.read(uidUserFirebase)!, newUserToData);
        ref.read(userDataProvider.notifier).update((o) => newUserToData);
        ref.read(premiumProvider.notifier).init();
      }
    }
  }

  int daysRemainingSubscription() {
    int? dataMilsSub = ref.read(userDataProvider)?.subscription!.dateEnd;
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
    UserModel? user = ref.read(userDataProvider);
    int? milsEnd = user?.subscription!.dateEnd;
    int? milsStart = user?.subscription!.dateStart;
    if (milsStart != null && milsEnd != null) {
      final totalDays =
          DateTime.fromMillisecondsSinceEpoch(
            milsEnd,
          ).difference(DateTime.fromMillisecondsSinceEpoch(milsStart)).inDays;
      return totalDays;
    }
    return 0;
  }

  int? remainingAmount() {
    UserModel? user = ref.read(userDataProvider);
    int? totalAmount = user?.subscription!.amount;
    int? totalDays = allDaysInSubscription();
    int? daysLeft = daysRemainingSubscription();
    if (totalAmount != null) {
      if (daysLeft <= 0) return 0;
      if (daysLeft >= totalDays) return totalAmount;

      return ((totalAmount / totalDays) * daysLeft).round();
    }
    return null;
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
    return "paymentData: $payData, currentPayStatus: $currentPayStatus, isLoad: $isLoad";
  }
}
