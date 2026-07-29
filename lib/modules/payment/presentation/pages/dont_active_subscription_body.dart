import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/presentation/widgets/sing_out_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DontActiveSubscriptionBody extends ConsumerStatefulWidget {
  const DontActiveSubscriptionBody({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _DontActiveSubscriptionBodyState();
}

class _DontActiveSubscriptionBodyState
    extends ConsumerState<DontActiveSubscriptionBody> {
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Чтобы пользоваться приложением — оплатите подписку.',
                textAlign: TextAlign.center,
                style: AppTypography.h2,
              ),
              const SizedBox(height: AppSpacing.lg),
              payButton(),
              const SizedBox(height: AppSpacing.sm),
              signOutButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget signOutButton() {
    return AppSecondaryButton(
      label: 'Выйти из аккаунта',
      onPressed: () {
        DialogService.showMyDialog(
          context,
          (dContext) => SignOutDialog(dialogContext: dContext),
        );
      },
    );
  }

  Widget payButton() {
    return AppPrimaryButton(
      label: 'Купить подписку',
      onPressed: () {
        toPremiumPay(context);
      },
    );
  }
}
