import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:flutter/material.dart';

/// Soft background scaffold content wrapper.
class AppScaffoldBody extends StatelessWidget {
  const AppScaffoldBody({
    super.key,
    required this.child,
    this.padding,
    this.scrollable = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      child: child,
    );
    return ColoredBox(
      color: AppColors.background,
      child: scrollable ? SingleChildScrollView(child: content) : content,
    );
  }
}
