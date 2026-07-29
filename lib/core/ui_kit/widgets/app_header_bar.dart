import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_typography.dart';
import 'package:flutter/material.dart';

/// Template header: leading | centered title | trailing.
class AppHeaderBar extends StatelessWidget {
  const AppHeaderBar({
    super.key,
    this.title,
    this.leading,
    this.trailing,
    this.onBack,
  });

  final String? title;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: leading ??
                  (onBack != null
                      ? IconButton(
                          onPressed: onBack,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          color: AppColors.ink,
                        )
                      : const SizedBox.shrink()),
            ),
            Expanded(
              child: title == null
                  ? const SizedBox.shrink()
                  : Text(
                      title!,
                      textAlign: TextAlign.center,
                      style: AppTypography.h3,
                    ),
            ),
            SizedBox(
              width: 48,
              child: trailing ?? const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
