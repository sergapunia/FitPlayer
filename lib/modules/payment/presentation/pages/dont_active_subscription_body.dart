import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/auth/presentation/widgets/sing_out_dialog.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Чтобы пользоваться приложением - оплатите подписку.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            payButton(),
            signOutButton(),
          ],
        ),
      ),
    );
  }

  Widget signOutButton() {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade300),
      onPressed: () {
        DialogService.showMyDialog(context, (dContext)=>SignOutDialog(dialogContext: dContext,));
      },
      child: Text("Выйти из аккаунта", style: TextStyle(color: Colors.black)),
    );
  }

  Widget payButton() {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
      onPressed: () {
        toPremiumPay(context);
      },
      child: Text("Купить подписку", style: TextStyle(color: Colors.white)),
    );
  }
}
