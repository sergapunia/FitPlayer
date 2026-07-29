import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_radii.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_typography.dart';
import 'package:flutter/material.dart';

/// Track-list style row: index/leading | title+meta+subtitle | trailing.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.meta,
    this.indexLabel,
    this.leading,
    this.trailing,
    this.isActive = false,
    this.onTap,
    this.onTrailingTap,
  });

  final String title;
  final String? subtitle;
  /// Строка над статусом (программа, напр. BODYATTACK 100).
  final String? meta;
  final String? indexLabel;
  final Widget? leading;
  final Widget? trailing;
  final bool isActive;
  final VoidCallback? onTap;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.xxs,
      ),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.input,
          side: BorderSide(
            color: isActive
                ? AppColors.ink.withValues(alpha: 0.12)
                : AppColors.border.withValues(alpha: 0.85),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.input,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: leading != null ? 52 : 36,
                  child: leading ??
                      (isActive
                          ? Icon(
                              Icons.graphic_eq_rounded,
                              size: 20,
                              color: AppColors.ink,
                            )
                          : Text(
                              indexLabel ?? '',
                              style: AppTypography.caption.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            )),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.h3.copyWith(
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      if (meta != null && meta!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          meta!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            color: AppColors.ink.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption,
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null)
                  trailing!
                else if (onTrailingTap != null)
                  IconButton(
                    onPressed: onTrailingTap,
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      color: AppColors.secondaryText,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
