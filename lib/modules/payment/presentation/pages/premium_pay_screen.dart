import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/item_pay_widget.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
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
    PremiumState state = ref.watch(premiumProvider);
    items = state.premiumItems;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: Icon(Icons.arrow_back),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: EdgeInsetsGeometry.symmetric(vertical: 12),
                        child: Text(
                          "Выберите план",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      ...items.map(
                        (e) => GestureDetector(
                          onTap: () {
                            selectItem(items.indexOf(e));
                          },
                          child: ItemPayWidget(
                            item: e,
                            isSelected: currentItem == items.indexOf(e),
                          ),
                        ),
                      ),
                      buttonPay(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buttonPay() {
    return GestureDetector(
      onTap: () {
        if (currentItem >= 0) {
          ref
              .read(paymentTinkofProvider.notifier)
              .initPayment(context, items[currentItem]);
        }
      },
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 12),
        padding: EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color:
              currentItem != -1 ? Colors.green.shade300 : Colors.grey.shade300,
        ),
        child: Text(
          "К оплате",
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
