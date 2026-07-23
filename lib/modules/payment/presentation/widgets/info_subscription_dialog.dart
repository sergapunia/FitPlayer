import 'package:fitplayer_flutter/core/domain/services/date_service.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/warning_cansel_subscription_dialog.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class InfoSubscriptionDialog extends ConsumerStatefulWidget {
  const InfoSubscriptionDialog({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _InfoSubscriptionDialogState();
}

class _InfoSubscriptionDialogState
    extends ConsumerState<InfoSubscriptionDialog> {
  @override
  Widget build(BuildContext context) {
    UserModel? user = ref.watch(userDataProvider);
    PremiumState state = ref.watch(premiumProvider);
    return AlertDialog(
      content:
          user == null || state.premiumDuration == null
              ? Center(child: Text("Нет информации о юзере."))
              : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  infoSubscription(user),
                  remainingInfo(state),

                  canselSubscriptionButton(),
                ],
              ),
    );
  }

  Widget remainingInfo(PremiumState state) {
    return Column(
      children: [
        Text("Закончится через: "),
        Text("${state.premiumDuration!.inDays} дней"),
      ],
    );
  }

  Widget canselSubscriptionButton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () async {
            DialogService.showMyDialog(
              context,
              (dContext)=> WarningCanselSubscriptionDialog(dialogContext: dContext),
            );
          },
          child: Container(
            margin: EdgeInsets.only(top: 12),
            padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              "Отменить подписку.",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
        Text(
          "(при отмене подписки вы не сможете пользоваться функционалом приложения до покупки новой подписки\nСрок возврата денег на карту: в течении 10 рабочих дней после отмены подписки.)",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade400),
        ),
      ],
    );
  }

  Widget infoSubscription(UserModel user) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Подписка действительна до: ${DateService.formatToDate(DateTime.fromMillisecondsSinceEpoch(user.subscription?.dateEnd ?? 0))}",
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
