import 'package:fitplayer_flutter/core/riverpod/theme_mode_provider.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Переключатель светлой / тёмной темы (солнце / луна).
class ThemeModeSetting extends ConsumerWidget {
  const ThemeModeSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDark = switch (mode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformDark,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Тема', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xxs),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.input,
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.softSm,
          ),
          child: Row(
            children: [
              Icon(
                Icons.wb_sunny_outlined,
                color: isDark ? AppColors.secondaryText : AppColors.ink,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  isDark ? 'Тёмная' : 'Светлая',
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch.adaptive(
                value: isDark,
                onChanged: (v) =>
                    ref.read(themeModeProvider.notifier).setDark(v),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                Icons.dark_mode_outlined,
                color: isDark ? AppColors.ink : AppColors.secondaryText,
                size: 22,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
