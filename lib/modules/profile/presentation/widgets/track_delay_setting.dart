import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/domain/services/track_delay_settings.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/track_delay_provider.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Настройка паузы между треками: колесо минут / секунд.
class TrackDelaySetting extends ConsumerWidget {
  const TrackDelaySetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(trackDelayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Пауза между треками', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xxs),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openPicker(context, ref, delay),
            borderRadius: AppRadii.input,
            child: Container(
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
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.softFill,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.timer_outlined,
                      color: AppColors.ink,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TrackDelaySettings.format(delay),
                          style: AppTypography.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          delay <= Duration.zero
                              ? 'Треки идут без паузы'
                              : 'После трека — таймер перед следующим',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.secondaryText,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openPicker(
    BuildContext context,
    WidgetRef ref,
    Duration current,
  ) async {
    var draft = current;
    final saved = await showModalBottomSheet<Duration>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTop,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Пауза между треками', style: AppTypography.h2),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Минуты и секунды',
                  style: AppTypography.caption,
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 180,
                  child: CupertinoTheme(
                    data: CupertinoThemeData(
                      textTheme: CupertinoTextThemeData(
                        pickerTextStyle: TextStyle(
                          fontSize: 22,
                          color: AppColors.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    child: CupertinoTimerPicker(
                      mode: CupertinoTimerPickerMode.ms,
                      initialTimerDuration: current > Duration.zero
                          ? current
                          : Duration.zero,
                      minuteInterval: 1,
                      secondInterval: 1,
                      onTimerDurationChanged: (d) => draft = d,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppSecondaryButton(
                        label: 'Выкл',
                        onPressed: () =>
                            Navigator.of(ctx).pop(Duration.zero),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppPrimaryButton(
                        label: 'Сохранить',
                        onPressed: () => Navigator.of(ctx).pop(draft),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (saved != null) {
      await ref.read(trackDelayProvider.notifier).setDelay(saved);
    }
  }
}
