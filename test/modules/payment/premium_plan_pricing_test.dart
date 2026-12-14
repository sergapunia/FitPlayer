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

  test('quarter benefit is calculated from monthly price', () {
    final benefit = PremiumPlanPricing.benefitFor(quarter, month);
    expect(benefit.months, 3);
    expect(benefit.fullPrice, 90000);
    expect(benefit.savedAmount, 10100);
    expect(benefit.discountPercent, 11);
    expect(benefit.monthlyEquivalent, 26633);
    expect(benefit.hasSavings, isTrue);
  });

  test('year benefit includes percent, savings and free months', () {
    final benefit = PremiumPlanPricing.benefitFor(year, month);
    expect(benefit.months, 12);
    expect(benefit.fullPrice, 360000);
    expect(benefit.savedAmount, 60100);
    expect(benefit.discountPercent, 17);
    expect(benefit.freeMonths, 2);
    expect(benefit.monthlyEquivalent, 24992);
  });

  test('best value is the plan with the biggest discount', () {
    expect(
      PremiumPlanPricing.bestValueId([month, quarter, year]),
      'y',
    );
  });
}
