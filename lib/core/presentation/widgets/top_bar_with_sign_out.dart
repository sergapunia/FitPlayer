import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/presentation/widgets/cache_reset_button.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/presentation/widgets/cloud_source_indicator.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/riverpod/cloud_source_switch_access_provider.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/timer_demo_period.dart';
import 'package:fitplayer_flutter/modules/support/riverpod/support_report_actions.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TopBarWithSignOut extends ConsumerStatefulWidget {
  const TopBarWithSignOut({super.key});

  @override
  ConsumerState<TopBarWithSignOut> createState() =>
      _TopBarWithSignOutState();
}

class _TopBarWithSignOutState extends ConsumerState<TopBarWithSignOut> {
  bool _resettingCache = false;

  Future<void> _resetCache() async {
    if (_resettingCache) return;
    setState(() => _resettingCache = true);
    try {
      await ref.read(yandexDiscState.notifier).resetAllCache();
      if (!mounted) return;
      AppSnack.show(context, 'Кэш сброшен');
    } catch (e) {
      if (!mounted) return;
      AppSnack.show(context, 'Не удалось сбросить кэш');
    } finally {
      if (mounted) setState(() => _resettingCache = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    User? user = ref.watch(userInfoProvider);
    final canSelectCloudSource = ref.watch(canSelectCloudSourceProvider);
    ref.watch(yandexDiscState);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                if (user != null) ...[
                  iconBody(),
                  vipPanel(),
                ],
              ],
            ),
          ),
          if (kDebugMode) ...[
            IconButton(
              tooltip: 'Открыть пейволл',
              onPressed: () => toPremiumPay(context),
              icon: Icon(
                Icons.workspace_premium_outlined,
                size: 22,
                color: AppColors.secondaryText,
              ),
            ),
          ],
          if (canSelectCloudSource) ...[
            CacheResetButton(
              busy: _resettingCache,
              onReset: _resetCache,
            ),
            const SizedBox(width: AppSpacing.xs),
            ValueListenableBuilder(
              valueListenable:
                  CloudStorageRepository.shared.activeProviderNotifier,
              builder: (context, active, _) {
                return CloudProviderSwitchButton(
                  activeProvider: active,
                  forcedProvider: CloudStorageRepository.shared.forcedProvider,
                  onCycle: () =>
                      ref.read(yandexDiscState.notifier).cycleCloudProvider(),
                );
              },
            ),
          ],
          if (user != null) reportProblemButton(context),
        ],
      ),
    );
  }

  Widget reportProblemButton(BuildContext context) {
    return IconButton(
      onPressed: () => shareSupportReport(context, ref),
      tooltip: 'Отправить отчёт об ошибке',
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
