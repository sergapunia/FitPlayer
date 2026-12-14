import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';

/// Выгода тарифа относительно помесячной покупки.
class PremiumPlanBenefit {
  final int months;
  final int fullPrice;
  final int savedAmount;
  final int monthlyEquivalent;
  final int discountPercent;
  final int freeMonths;

  const PremiumPlanBenefit({
    required this.months,
    required this.fullPrice,
    required this.savedAmount,
    required this.monthlyEquivalent,
    required this.discountPercent,
    required this.freeMonths,
  });

  bool get hasSavings => savedAmount > 0 && discountPercent > 0;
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

  static int monthlyEquivalent(PremiumItem item, PremiumItem monthly) {
    final months = monthsCovered(item, monthly);
    if (months <= 0) return item.amount;
    return (item.amount / months).round();
  }

  /// Скидка, экономия в копейках и бесплатные месяцы. Для базового тарифа — расчёт без экономии.
  static PremiumPlanBenefit benefitFor(
    PremiumItem item,
    PremiumItem monthly,
  ) {
    final months = monthsCovered(item, monthly);
    final monthlyEquivalentAmount = monthlyEquivalent(item, monthly);
    if (monthly.amount <= 0 || months <= 1) {
      return PremiumPlanBenefit(
        months: months,
        fullPrice: item.amount,
        savedAmount: 0,
        monthlyEquivalent: monthlyEquivalentAmount,
        discountPercent: 0,
        freeMonths: 0,
      );
    }

    final fullPrice = monthly.amount * months;
    final saved = fullPrice > item.amount ? fullPrice - item.amount : 0;
    final discountPercent =
        fullPrice <= 0 ? 0 : ((saved * 100) / fullPrice).round();
    final freeMonths =
        monthly.amount <= 0 ? 0 : (saved / monthly.amount).floor();

    return PremiumPlanBenefit(
      months: months,
      fullPrice: fullPrice,
      savedAmount: saved,
      monthlyEquivalent: monthlyEquivalentAmount,
      discountPercent: discountPercent,
      freeMonths: freeMonths,
    );
  }

  static String? bestValueId(List<PremiumItem> items) {
    final monthly = monthlyBase(items);
    if (monthly == null) return null;
    PremiumItem? best;
    var bestDiscount = 0;
    for (final item in items) {
      final benefit = benefitFor(item, monthly);
      if (benefit.discountPercent > bestDiscount) {
        bestDiscount = benefit.discountPercent;
        best = item;
      }
    }
    return best?.id;
  }

  static String formatRubles(int amountKopecks) {
    final rubles = amountKopecks / 100;
    if (rubles == rubles.roundToDouble()) {
      return '${rubles.toInt()} ₽';
    }
    return '${rubles.toStringAsFixed(2)} ₽';
  }
}
