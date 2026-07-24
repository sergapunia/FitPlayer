import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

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
              ? succesBody()
              : errorBody(state.currentPayStatus?.status ?? ""),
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

  Widget succesBody() {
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
