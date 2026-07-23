import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/modules/auth/presentation/widgets/sing_out_dialog.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/tinkof_payment_repo.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/timer_demo_period.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TopBarWithSignOut extends ConsumerStatefulWidget {
  const TopBarWithSignOut({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _TopBarWithSignOutState();
}

class _TopBarWithSignOutState extends ConsumerState<TopBarWithSignOut> {
  @override
  Widget build(BuildContext context) {
    User? user = ref.watch(userInfoProvider);
    return user == null
        ? SizedBox.shrink()
        : Padding(
          padding: EdgeInsetsGeometry.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Row(children: [iconBody(), vipPanel()])),
            ],
          ),
        );
  }

  Widget vipPanel() {
    return TimerDemoPeriod();
  }

  Widget iconBody() {
    return Container(
      height: 25,
      width: 25,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(100)),
      child: ClipRRect(
        borderRadius: BorderRadiusGeometry.circular(100),
        child: Image.asset("assets/icon.jpeg", fit: BoxFit.cover),
      ),
    );
  }
}
