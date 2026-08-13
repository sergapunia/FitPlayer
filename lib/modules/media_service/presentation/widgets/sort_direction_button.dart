import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';

/// Компактная кнопка фильтра: иконка фильтра + стрелка направления сортировки.
class SortDirectionButton extends StatelessWidget {
  const SortDirectionButton({
    super.key,
    required this.descending,
    required this.onPressed,
  });

  final bool descending;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: AppRadii.pillRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_list_rounded,
                size: 16,
                color: AppColors.secondaryText,
              ),
              const SizedBox(width: 2),
              Icon(
                descending
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                size: 14,
                color: AppColors.secondaryText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
