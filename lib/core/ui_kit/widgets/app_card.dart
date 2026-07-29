import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_radii.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_shadows.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:flutter/material.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.card,
        boxShadow: elevated ? AppShadows.softSm : null,
        border: elevated ? null : Border.all(color: AppColors.border),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.card,
        child: box,
      ),
    );
  }
}
