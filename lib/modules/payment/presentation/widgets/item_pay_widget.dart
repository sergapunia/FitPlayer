import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ItemPayWidget extends ConsumerStatefulWidget {
  const ItemPayWidget({
    super.key,
    required this.item,
    required this.isSelected,
  });
  final PremiumItem item;
  final bool isSelected;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _ItemPayWidgetState();
}

class _ItemPayWidgetState extends ConsumerState<ItemPayWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width,
      margin: EdgeInsets.only(left: 12, right: 12, bottom: 8),
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color:widget.isSelected?Colors.amber.shade300: Colors.grey.shade300,
        border: Border.all(color: widget.isSelected? Colors.white: Colors.transparent),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            widget.item.name,
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
          Text(
            "${widget.item.amount / 100} ₽",
            style: TextStyle(fontWeight: FontWeight.w300),
          ),
        ],
      ),
    );
  }
}
