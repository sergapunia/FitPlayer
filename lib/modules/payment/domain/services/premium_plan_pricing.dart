import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';

/// Выгода тарифа относительно помесячной покупки.
class PremiumPlanBenefit {
  final int? discountPercent;
  final int? freeMonths;

  const PremiumPlanBenefit({
    this.discountPercent,
    this.freeMonths,
  });
}

class PremiumPlanPricing {
  PremiumPlanPricing._();

  /// Месяц → квартал → год (по durationDays).
  static List<PremiumItem> sortedByDuration(List<PremiumItem> items) {
    final sorted = List<PremiumItem>.from(items);
    sorted.sort((a, b) => a.durationDays.compareTo(b.durationDays));
    return sorted;
  }

  /// Базовый месячный тариф — с минимальной длительностью.
  static PremiumItem? monthlyBase(List<PremiumItem> items) {
    if (items.isEmpty) return null;
    return sortedByDuration(items).first;
  }

  /// Сколько «месяцев» в тарифе относительно базового.
  static int monthsCovered(PremiumItem item, PremiumItem monthly) {
    if (monthly.durationDays <= 0) return 1;
    return (item.durationDays / monthly.durationDays).round().clamp(1, 120);
  }

  /// Скидка и бесплатные месяцы. Для базового тарифа — null.
  /// «+N бесплатных месяцев» показываем для длинных планов (≥ 11 мес.).
  static PremiumPlanBenefit? benefitFor(
    PremiumItem item,
    PremiumItem monthly,
  ) {
    if (item.id == monthly.id || item.durationDays <= monthly.durationDays) {
      return null;
    }
    if (monthly.amount <= 0) return null;

    final months = monthsCovered(item, monthly);
    if (months <= 1) return null;

    final fullPrice = monthly.amount * months;
    if (fullPrice <= item.amount) return null;

    final saved = fullPrice - item.amount;
    final discountPercent = ((saved * 100) / fullPrice).round();
    if (discountPercent <= 0) return null;

    final freeMonths = (saved / monthly.amount).round();
    final showFreeMonths = months >= 11 && freeMonths > 0;

    // Для годовых планов показываем только бесплатные месяцы, без %.
    if (showFreeMonths) {
      return PremiumPlanBenefit(
        discountPercent: null,
        freeMonths: freeMonths,
      );
    }

    return PremiumPlanBenefit(
      discountPercent: discountPercent,
      freeMonths: null,
    );
  }
}
