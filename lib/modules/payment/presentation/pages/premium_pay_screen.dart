import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/init_payment_ui_result.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppHeaderBar(
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Text('Выберите план', style: AppTypography.h2),
                    ),
                    ...List.generate(items.length, (index) {
                      final item = items[index];
                      final monthly = PremiumPlanPricing.monthlyBase(items);
                      final benefit = monthly == null
                          ? null
                          : PremiumPlanPricing.benefitFor(item, monthly);
                      return GestureDetector(
                        onTap: () => selectItem(index),
                        child: ItemPayWidget(
                          item: item,
                          isSelected: currentItem == index,
                          benefit: benefit,
                        ),
                      );
                    }),
                    buttonPay(),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onPayTap() async {
    if (currentItem < 0) return;
    final result = await ref
        .read(paymentTinkofProvider.notifier)
        .initPayment(items[currentItem]);
    if (!mounted) return;
    switch (result.action) {
      case InitPaymentUiAction.notAuthorized:
      case InitPaymentUiAction.paymentError:
      case InitPaymentUiAction.missingUrl:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message ?? 'Ошибка оплаты')),
        );
      case InitPaymentUiAction.openWebView:
        final url = result.paymentUrl;
        if (url != null) {
          await WebViewUseCase.toWebViewPage(context, ref, url);
        }
    }
  }

  Widget buttonPay() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: AppPrimaryButton(
        label: 'К оплате',
        onPressed: currentItem != -1 ? _onPayTap : null,
      ),
    );
  }
}
