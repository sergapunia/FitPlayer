import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final month = PremiumItem(
    id: 'm',
    name: '1 Месяц',
    amount: 30000,
    durationDays: 30,
  );
  final quarter = PremiumItem(
    id: 'q',
    name: '3 Месяца',
    amount: 79900,
    durationDays: 90,
  );
  final year = PremiumItem(
    id: 'y',
    name: '1 Год',
    amount: 299900,
    durationDays: 365,
  );

  test('sorts month → quarter → year', () {
    final sorted = PremiumPlanPricing.sortedByDuration([year, month, quarter]);
    expect(sorted.map((e) => e.id), ['m', 'q', 'y']);
  });

  test('quarter shows percent benefit vs monthly', () {
    final benefit = PremiumPlanPricing.benefitFor(quarter, month);
    expect(benefit, isNotNull);
    expect(benefit!.discountPercent, isNotNull);
    expect(benefit.freeMonths, isNull);
  });

  test('year shows free months, not percent', () {
    final benefit = PremiumPlanPricing.benefitFor(year, month);
    expect(benefit, isNotNull);
    expect(benefit!.discountPercent, isNull);
    expect(benefit.freeMonths, greaterThan(0));
  });
}
