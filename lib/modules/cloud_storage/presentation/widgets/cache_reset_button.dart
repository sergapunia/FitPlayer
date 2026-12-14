import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';

class CacheResetButton extends StatelessWidget {
  const CacheResetButton({
    super.key,
    required this.onReset,
    this.busy = false,
  });

  final VoidCallback onReset;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Сбросить кэш каталога и превью',
      child: InkWell(
        onTap: busy ? null : onReset,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: AppColors.softFill,
            border: Border.all(
              color: AppColors.secondaryText.withValues(alpha: 0.35),
            ),
          ),
          child: busy
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.6),
                )
              : Icon(
                  Icons.cached_rounded,
                  size: 16,
                  color: AppColors.ink,
                ),
        ),
      ),
    );
  }
}
