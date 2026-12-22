import 'package:fitplayer_flutter/modules/payment/domain/services/pending_payment_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 22, 16, 40);

  Map<String, dynamic> pay(String id, {int amount = 30000, int? savedAtMs}) {
    return {
      'Success': true,
      'PaymentId': id,
      'OrderId': 'order-$id',
      'Amount': amount,
      'savedAtMs': savedAtMs ?? now.millisecondsSinceEpoch,
    };
  }

  test('keeps both inits instead of overwriting the last one', () {
    var items = <Map<String, dynamic>>[];
    items = upsertPendingPayment(items, pay('9866551331', amount: 79900), now: now);
    items = upsertPendingPayment(items, pay('9866599495', amount: 30000), now: now);
    expect(
      items.map((e) => e['PaymentId']).toList(),
      ['9866599495', '9866551331'],
    );
  });

  test('remove drops only the finished payment', () {
    var items = [
      pay('9866599495'),
      pay('9866551331', amount: 79900),
    ];
    items = removePendingPayment(items, '9866551331');
    expect(items.map((e) => e['PaymentId']).toList(), ['9866599495']);
  });

  test('prunes payments older than 7 days', () {
    final stale = now.subtract(const Duration(days: 8)).millisecondsSinceEpoch;
    final items = prunePendingPayments(
      [
        pay('old', savedAtMs: stale),
        pay('fresh'),
      ],
      now: now,
    );
    expect(items.map((e) => e['PaymentId']).toList(), ['fresh']);
  });
}
