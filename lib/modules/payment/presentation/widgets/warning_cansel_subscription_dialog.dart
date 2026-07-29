import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WarningCanselSubscriptionDialog extends ConsumerStatefulWidget {
  const WarningCanselSubscriptionDialog({
    super.key,
    required this.dialogContext,
  });
  final BuildContext dialogContext;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _WarningCanselSubscriptionDialogState();
}

class _WarningCanselSubscriptionDialogState
    extends ConsumerState<WarningCanselSubscriptionDialog> {
  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Отмена подписки',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Вы можете вернуть:\n${ref.read(premiumProvider.notifier).calculateRemainingAmountForCancel() / 100}₽',
            textAlign: TextAlign.center,
            style: AppTypography.h2,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Вы уверены, что хотите отменить подписку?\nДоступ к приложению будет приостановлен.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyRegular,
          ),
        ],
      ),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Отписаться',
          expanded: false,
          onPressed: () async {
            await ref.read(paymentTinkofProvider.notifier).canselSubscription();
            if (context.mounted) {
              Navigator.pop(context);
            }
            if (widget.dialogContext.mounted) {
              Navigator.pop(widget.dialogContext);
            }
          },
        ),
      ],
    );
  }
}
