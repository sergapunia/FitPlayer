import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/timer_widget.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/info_subscription_dialog.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TimerDemoPeriod extends ConsumerStatefulWidget {
  const TimerDemoPeriod({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _TimerDemoPeriodState();
}

class _TimerDemoPeriodState extends ConsumerState<TimerDemoPeriod> {
  @override
  Widget build(BuildContext context) {
    PremiumState state = ref.watch(premiumProvider);
    final isFullAccess = ref.watch(isVisiblePremiumProvider);
    return !isFullAccess
        ? const SizedBox.shrink()
        : state.demoDuration == null && state.premiumDuration == null
        ? const SizedBox.shrink()
        : state.isPremium
        ? premiumWidget()
        : demoTimer(state);
  }

  Widget premiumWidget() {
    return GestureDetector(
      onTap: () {
        DialogService.showMyDialog(
          context,
          (dContext) => InfoSubscriptionDialog(),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          borderRadius: AppRadii.pillRadius,
          color: AppColors.softFill,
          boxShadow: AppShadows.softSm,
        ),
        child: Image.asset('assets/icons/crown.png', height: 25, width: 25),
      ),
    );
  }

  Widget demoTimer(PremiumState state) {
    return Expanded(
      child: InkWell(
        onTap: () {
          toPremiumPay(context);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                borderRadius: AppRadii.input,
                color: AppColors.softFill,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Demo: ', style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  )),
                  (state.demoDuration?.inDays ?? 0) > 0
                      ? Text(
                          '${state.demoDuration!.inDays} д.',
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        )
                      : CountdownTimer(
                          duration: state.demoDuration!,
                          onFinished: () {
                            ref.read(premiumProvider.notifier).chekTimeForDemo();
                          },
                        ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.xxs),
              margin: const EdgeInsets.only(top: AppSpacing.xxs),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadii.input,
                boxShadow: AppShadows.softSm,
              ),
              child: Text(
                'Стать Premium',
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
