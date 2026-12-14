import 'package:fitplayer_flutter/core/routes/app_navigator_key.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/services/payment_result_dialog.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePaymentTinkNotif extends PaymentTinkNotif {
  _FakePaymentTinkNotif({required super.ref});

  @override
  Future<void> chekCurrentPayment({int attempt = 0}) async {}
}

void main() {
  testWidgets('show без navigator не бросает исключение', (tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final shown = PaymentResultDialog.show();
    await tester.pump();
    await shown;
  });

  testWidgets('show открывает диалог через navigatorKey', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          paymentTinkofProvider.overrideWith(
            (ref) => _FakePaymentTinkNotif(ref: ref),
          ),
        ],
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          home: const Scaffold(body: Text('home')),
        ),
      ),
    );

    final shown = PaymentResultDialog.show();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(
      find.text('Произошла ошибка при оформлении подписки'),
      findsOneWidget,
    );

    appNavigatorKey.currentState?.pop();
    await tester.pump();
    await shown;
  });
}
