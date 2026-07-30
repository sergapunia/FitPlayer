import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_radii.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_typography.dart';
import 'package:flutter/material.dart';

class AppDialogShell extends StatelessWidget {
  const AppDialogShell({
    super.key,
    this.title,
    required this.content,
    this.actions,
  });

  final String? title;
  final Widget content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadii.card),
      title: title == null
          ? null
          : Text(title!, style: AppTypography.h2, textAlign: TextAlign.center),
      content: content,
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      actionsAlignment: MainAxisAlignment.end,
      actions: actions == null || actions!.isEmpty
          ? null
          : [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < actions!.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.sm),
                    actions![i],
                  ],
                ],
              ),
            ],
    );
  }
}
