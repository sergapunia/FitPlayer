import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/timer_demo_period.dart';
import 'package:fitplayer_flutter/modules/support/presentation/widgets/report_problem_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TopBarWithSignOut extends ConsumerStatefulWidget {
  const TopBarWithSignOut({super.key});

  @override
  ConsumerState<TopBarWithSignOut> createState() =>
      _TopBarWithSignOutState();
}

class _TopBarWithSignOutState extends ConsumerState<TopBarWithSignOut> {
  @override
  Widget build(BuildContext context) {
    User? user = ref.watch(userInfoProvider);
    return user == null
        ? const SizedBox.shrink()
        : Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(child: Row(children: [iconBody(), vipPanel()])),
              reportProblemButton(context),
            ],
          ),
        );
  }

  Widget reportProblemButton(BuildContext context) {
    return IconButton(
      onPressed: () => showReportProblemDialog(context),
      tooltip: 'Связь с разработчиком',
      icon: Icon(
        Icons.forum_outlined,
        size: 22,
        color: AppColors.secondaryText,
      ),
    );
  }

  Widget vipPanel() {
    return const Padding(
      padding: EdgeInsets.only(left: AppSpacing.sm),
      child: TimerDemoPeriod(),
    );
  }

  Widget iconBody() {
    return Container(
      height: 36,
      width: 36,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: AppShadows.softSm,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset('assets/icon.jpeg', fit: BoxFit.cover),
      ),
    );
  }
}
