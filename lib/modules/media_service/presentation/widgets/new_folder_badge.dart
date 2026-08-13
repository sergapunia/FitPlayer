import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';

/// Маленький бейдж в правом верхнем углу карточки («Новое» / «Скоро»).
class FolderCornerBadge extends StatelessWidget {
  const FolderCornerBadge({
    super.key,
    required this.label,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.ink;
    final fg = foregroundColor ?? AppColors.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: 10,
          height: 1.2,
        ),
      ),
    );
  }
}

class NewFolderBadge extends StatelessWidget {
  const NewFolderBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return const FolderCornerBadge(label: 'Новое');
  }
}

class SoonFolderBadge extends StatelessWidget {
  const SoonFolderBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return FolderCornerBadge(
      label: 'Скоро',
      backgroundColor: AppColors.secondaryText,
      foregroundColor: AppColors.surface,
    );
  }
}

class WithNewFolderBadge extends StatelessWidget {
  const WithNewFolderBadge({
    super.key,
    required this.show,
    required this.child,
    this.badge = const NewFolderBadge(),
  });

  final bool show;
  final Widget child;
  final Widget badge;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: AppSpacing.xxs,
          right: AppSpacing.page - 2,
          child: badge,
        ),
      ],
    );
  }
}
