import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/timer_widget.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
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
    bool isRu = ref.watch(isVisiblePremiumProvider);
    return !isRu
        ? SizedBox.shrink()
        : state.demoDuration == null && state.premiumDuration == null
        ? SizedBox.shrink()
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
        padding: EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(100),
          color: Colors.green.shade200,
        ),
        child: Image.asset("assets/icons/crown.png", height: 25, width: 25),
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
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: Colors.amber,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Demo: ", style: TextStyle(fontWeight: FontWeight.bold)),
                  (state.demoDuration?.inDays ?? 0) > 0
                      ? Text(
                        "${state.demoDuration!.inDays} д.",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      )
                      : CountdownTimer(
                        duration: state.demoDuration!,
                        onFinished: () {},
                      ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.all(4),
              margin: EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                "Стать Premium",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
