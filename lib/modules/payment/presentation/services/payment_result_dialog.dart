import 'package:fitplayer_flutter/core/routes/app_navigator_key.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/dialog_info_payment.dart';
import 'package:flutter/material.dart';

/// Безопасный показ диалога результата оплаты через root Navigator.
class PaymentResultDialog {
  PaymentResultDialog._();

  static bool _visible = false;

  static Future<void> show() async {
    if (_visible) return;
    _visible = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final navigator = appNavigatorKey.currentState;
      final context = appNavigatorKey.currentContext;
      if (navigator == null || context == null || !context.mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        useRootNavigator: true,
        builder: (_) => const DialogInfoPayment(),
      );
    } finally {
      _visible = false;
    }
  }
}
