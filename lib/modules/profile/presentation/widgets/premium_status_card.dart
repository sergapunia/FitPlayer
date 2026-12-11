import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/timer_widget.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/info_subscription_dialog.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Карточка статуса подписки в профиле.
class PremiumStatusCard extends ConsumerWidget {
  const PremiumStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFullAccess = ref.watch(isVisiblePremiumProvider);
    if (!isFullAccess) return const SizedBox.shrink();

    final state = ref.watch(premiumProvider);
    final hasDemo = state.demoDuration != null;
    final hasPremium = state.premiumDuration != null || state.isPremium;

    if (!hasDemo && !hasPremium && !state.isAdmin) {
      return _card(
        onTap: () => toPremiumPay(context),
        child: Row(
          children: [
            _iconBox(Icons.workspace_premium_outlined),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FitPlayer Premium',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Откройте полный доступ',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            Text(
              'Подключить',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }

    if (state.isPremium || state.isAdmin) {
      final days = state.premiumDuration?.inDays;
      return _card(
        onTap: () {
          DialogService.showMyDialog(
            context,
            (_) => const InfoSubscriptionDialog(),
          );
        },
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.softFill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Image.asset('assets/icons/crown.png', fit: BoxFit.contain),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.isAdmin ? 'Admin' : 'Premium активен',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (days != null)
                    Text(
                      days > 0
                          ? 'Осталось $days дн.'
                          : 'Закончится сегодня',
                      style: AppTypography.caption,
                    )
                  else if (state.isAdmin)
                    Text('Полный доступ', style: AppTypography.caption),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.secondaryText,
            ),
          ],
        ),
      );
    }

    // Demo
    final demo = state.demoDuration!;
    return _card(
      onTap: () => toPremiumPay(context),
      child: Row(
        children: [
          _iconBox(Icons.hourglass_top_rounded),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Демо-период',
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                demo.inDays > 0
                    ? Text(
                        'Осталось ${demo.inDays} дн.',
                        style: AppTypography.caption,
                      )
                    : CountdownTimer(duration: demo, onFinished: () {}),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: AppRadii.pillRadius,
            ),
            child: Text(
              'Premium',
              style: AppTypography.caption.copyWith(
                color: AppColors.onPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox(IconData icon) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.softFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: AppColors.ink),
    );
  }

  Widget _card({required Widget child, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.card,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.card,
            boxShadow: AppShadows.softSm,
            border: Border.all(color: AppColors.border),
          ),
          child: child,
        ),
      ),
    );
  }
}
