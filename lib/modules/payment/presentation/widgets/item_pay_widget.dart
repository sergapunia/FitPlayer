import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_pricing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ItemPayWidget extends ConsumerStatefulWidget {
  const ItemPayWidget({
    super.key,
    required this.item,
    required this.isSelected,
    this.benefit,
  });
  final PremiumItem item;
  final bool isSelected;
  final PremiumPlanBenefit? benefit;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _ItemPayWidgetState();
}

class _ItemPayWidgetState extends ConsumerState<ItemPayWidget> {
  String get _priceLabel {
    final rubles = widget.item.amount / 100;
    if (rubles == rubles.roundToDouble()) {
      return '${rubles.toInt()} ₽';
    }
    return '${rubles.toStringAsFixed(2)} ₽';
  }

  @override
  Widget build(BuildContext context) {
    final benefit = widget.benefit;
    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      elevated: widget.isSelected,
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.sm,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        children: [
          Text(widget.item.name, style: AppTypography.h3),
          Text(_priceLabel, style: AppTypography.caption),
          if (benefit != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            if (benefit.discountPercent != null)
              Text(
                'Выгода ${benefit.discountPercent}%',
                style: AppTypography.caption.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (benefit.freeMonths != null)
              Text(
                _freeMonthsLabel(benefit.freeMonths!),
                style: AppTypography.caption.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ],
      ),
    );
  }

  String _freeMonthsLabel(int count) {
    return '+$count ${_freeMonthsPhrase(count)}';
  }

  String _freeMonthsPhrase(int count) {
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return 'бесплатный месяц';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return 'бесплатных месяца';
    }
    return 'бесплатных месяцев';
  }
}
