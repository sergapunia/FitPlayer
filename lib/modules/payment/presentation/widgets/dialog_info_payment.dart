import 'dart:developer';

import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/tinkof_payment_repo.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DialogInfoPayment extends ConsumerStatefulWidget {
  const DialogInfoPayment({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _DialogInfoPaymentState();
}

class _DialogInfoPaymentState extends ConsumerState<DialogInfoPayment> {
  void test() async {
    String id = "7136387768";
    StatusPayModel? status = await TinkofPaymentRepo().checkPaymentStatus(id);
    log("STATUS TEST: $status");
  }

  @override
  void initState() {
    init();
    super.initState();
  }

  void init() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(paymentTinkofProvider.notifier).chekCurrentPayment();
    });
  }

  @override
  Widget build(BuildContext context) {
    PaymentTinkofState state = ref.watch(paymentTinkofProvider);
    log("State payment tinkof: $state");
    return AlertDialog(
      content:
          state.isLoad || state.currentPayStatus?.status == "AUTHORIZED"
              ? loadBody()
              : state.currentPayStatus?.status == "CONFIRMED"
              ? succesBody(state)
              : errorBody(state.currentPayStatus?.status ?? ""),
    );
  }

  Widget canselPayButton(PaymentTinkofState state) {
    return TextButton(
      onPressed: () {
        TinkofPaymentRepo().cancelPayment(
          paymentId: state.currentPayStatus!.paymentId,
          amount: state.currentPayStatus!.amount,
        );
      },
      child: Text("Отменить платёж."),
    );
  }

  Widget errorBody(String status) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(Icons.cancel_outlined, color: Colors.red, size: 40),
        Text(
          status == "REJECTED"
              ? "На карте недостаточно средств."
              : "Произошла ошибка при оформлении подписки",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget succesBody(PaymentTinkofState state) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(Icons.check_circle_outline_sharp, color: Colors.green, size: 40),
        Text(
          "Подписка успешно оформлена!",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        // canselPayButton(state),
      ],
    );
  }

  Widget loadBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CircularProgressIndicator(color: Colors.amber),
        Text(
          "Проверяем платёж...",
          textAlign: TextAlign.center,

          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
