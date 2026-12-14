import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_look.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_pricing.dart';
import 'package:flutter/material.dart';

class ItemPayWidget extends StatelessWidget {
  const ItemPayWidget({
    super.key,
    required this.item,
    required this.isSelected,
    required this.look,
    this.benefit,
    this.isBestValue = false,
  });

  final PremiumItem item;
  final bool isSelected;
  final PremiumPlanLook look;
  final PremiumPlanBenefit? benefit;
  final bool isBestValue;

  @override
  Widget build(BuildContext context) {
    final benefit = this.benefit;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        borderRadius: AppRadii.card,
        border: Border.all(
          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.18),
          width: isSelected ? 2.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: look.glow.withValues(alpha: isSelected ? 0.45 : 0.22),
            blurRadius: isSelected ? 22 : 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppRadii.card,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: look.gradient),
              ),
            ),
            const Positioned.fill(child: _SportSlash()),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: AppTypography.h2.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (isBestValue)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: AppRadii.pillRadius,
                          ),
                          child: Text(
                            'Выгоднее всего',
                            style: AppTypography.label.copyWith(
                              color: const Color(0xFF111111),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      const SizedBox(width: AppSpacing.xs),
                      Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        color: Colors.white,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    PremiumPlanPricing.formatRubles(item.amount),
                    style: AppTypography.h1.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (benefit != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${PremiumPlanPricing.formatRubles(benefit.monthlyEquivalent)} в месяц',
                      style: AppTypography.body.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (benefit.hasSavings) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _BenefitChip(label: 'Выгода ${benefit.discountPercent}%'),
                          _BenefitChip(
                            label:
                                'Экономия ${PremiumPlanPricing.formatRubles(benefit.savedAmount)}',
                          ),
                          if (benefit.freeMonths > 0)
                            _BenefitChip(
                              label:
                                  '+${benefit.freeMonths} ${_freeMonthsPhrase(benefit.freeMonths)}',
                            ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _freeMonthsPhrase(int count) {
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) return 'месяц бесплатно';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return 'месяца бесплатно';
    }
    return 'месяцев бесплатно';
  }
}

class _SportSlash extends StatelessWidget {
  const _SportSlash();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _SportSlashPainter());
  }
}

class _SportSlashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.62, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * 0.38, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );

    final edge = Path()
      ..moveTo(size.width * 0.62, 0)
      ..lineTo(size.width * 0.38, size.height);
    canvas.drawPath(
      edge,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BenefitChip extends StatelessWidget {
  const _BenefitChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTypography.label.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
