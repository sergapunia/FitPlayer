import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/init_payment_ui_result.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_look.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/premium_plan_pricing.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/item_pay_widget.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/webview/domain/use_case/web_view_use_case.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PremiumPayScreen extends ConsumerStatefulWidget {
  const PremiumPayScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _PremiumPayScreenState();
}

class _PremiumPayScreenState extends ConsumerState<PremiumPayScreen> {
  List<PremiumItem> items = [];
  int currentItem = -1;
  bool _payInFlight = false;

  void selectItem(int index) {
    ref.read(currentItemSubscription.notifier).update((o) => items[index]);
    if (mounted) {
      setState(() {
        currentItem = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(premiumProvider);
    items = PremiumPlanPricing.sortedByDuration(state.premiumItems);
    final monthly = PremiumPlanPricing.monthlyBase(items);
    final bestId = PremiumPlanPricing.bestValueId(items);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppHeaderBar(
              title: 'Премиум',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Выберите план',
                      textAlign: TextAlign.center,
                      style: AppTypography.h1,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: Text(
                          'Тарифы не загрузились. Потяните экран назад и откройте оплату снова.',
                          textAlign: TextAlign.center,
                          style: AppTypography.body,
                        ),
                      ),
                    ...List.generate(items.length, (index) {
                      final item = items[index];
                      final benefit = monthly == null
                          ? null
                          : PremiumPlanPricing.benefitFor(item, monthly);
                      return GestureDetector(
                        onTap: () => selectItem(index),
                        child: ItemPayWidget(
                          item: item,
                          isSelected: currentItem == index,
                          look: PremiumPlanLook.forIndex(index),
                          benefit: benefit,
                          isBestValue: item.id == bestId,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: buttonPay(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onPayTap() async {
    if (currentItem < 0 || _payInFlight) return;
    setState(() => _payInFlight = true);
    try {
      final result = await ref
          .read(paymentTinkofProvider.notifier)
          .initPayment(items[currentItem]);
      if (!mounted) return;
      switch (result.action) {
        case InitPaymentUiAction.notAuthorized:
        case InitPaymentUiAction.paymentError:
        case InitPaymentUiAction.missingUrl:
          AppSnack.show(context, result.message ?? 'Ошибка оплаты');
        case InitPaymentUiAction.openWebView:
          final url = result.paymentUrl;
          if (url != null) {
            await WebViewUseCase.toWebViewPage(context, ref, url);
          }
      }
    } finally {
      if (mounted) setState(() => _payInFlight = false);
    }
  }

  Widget buttonPay() {
    return AppPrimaryButton(
      label: _payInFlight ? 'Подождите...' : 'К оплате',
      isLoading: _payInFlight,
      onPressed: currentItem != -1 && !_payInFlight ? _onPayTap : null,
    );
  }
}
