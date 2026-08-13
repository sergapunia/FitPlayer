import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String formatVideoTime(Duration d) {
  final total = d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// Полоса прогресса: фон → буфер → проиграно + thumb.
class VideoBufferedProgressBar extends ConsumerWidget {
  const VideoBufferedProgressBar({
    super.key,
    this.compact = false,
    this.onInteraction,
  });

  final bool compact;
  final VoidCallback? onInteraction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(videoPlayerProvider);
    final maxMs = state.duration.inMilliseconds;
    if (maxMs <= 0) {
      return SizedBox(height: compact ? 28 : 36);
    }

    final pos = state.position.inMilliseconds.clamp(0, maxMs).toDouble();
    final buf = state.buffer.inMilliseconds.clamp(0, maxMs).toDouble();

    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: compact ? 2.5 : 3.5,
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: compact ? 5 : 6.5,
        ),
        overlayShape: RoundSliderOverlayShape(
          overlayRadius: compact ? 12 : 14,
        ),
        activeTrackColor: AppColors.primary,
        inactiveTrackColor: Colors.white24,
        secondaryActiveTrackColor: Colors.white54,
        thumbColor: AppColors.onPrimary,
        overlayColor: AppColors.primary.withValues(alpha: 0.2),
      ),
      child: Slider(
        min: 0,
        max: maxMs.toDouble(),
        value: pos,
        secondaryTrackValue: buf,
        onChangeStart: (_) => onInteraction?.call(),
        onChanged: (v) {
          onInteraction?.call();
          ref
              .read(videoPlayerProvider.notifier)
              .seek(Duration(milliseconds: v.round()));
        },
        onChangeEnd: (_) => onInteraction?.call(),
      ),
    );
  }
}

/// Кнопки −15 / play / +15.
class VideoTransportControls extends ConsumerWidget {
  const VideoTransportControls({
    super.key,
    this.compact = false,
    this.onInteraction,
  });

  final bool compact;
  final VoidCallback? onInteraction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      videoPlayerProvider.select((s) => s.isPlaying),
    );
    final side = compact ? 36.0 : 42.0;
    final center = compact ? 44.0 : 52.0;
    final sideIcon = compact ? 20.0 : 24.0;
    final centerIcon = compact ? 26.0 : 30.0;

    void bump() => onInteraction?.call();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppCircleIconButton(
          icon: Icons.replay_10,
          backgroundColor: AppColors.ink.withValues(alpha: 0.45),
          iconColor: AppColors.onPrimary,
          size: side,
          iconSize: sideIcon,
          onPressed: () {
            bump();
            ref.read(videoPlayerProvider.notifier).seekBack15();
          },
        ),
        SizedBox(width: compact ? AppSpacing.sm : AppSpacing.md),
        AppCircleIconButton(
          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          backgroundColor: AppColors.primary.withValues(alpha: 0.92),
          iconColor: AppColors.onPrimary,
          size: center,
          iconSize: centerIcon,
          onPressed: () {
            bump();
            ref.read(videoPlayerProvider.notifier).togglePlay();
          },
        ),
        SizedBox(width: compact ? AppSpacing.sm : AppSpacing.md),
        AppCircleIconButton(
          icon: Icons.forward_10,
          backgroundColor: AppColors.ink.withValues(alpha: 0.45),
          iconColor: AppColors.onPrimary,
          size: side,
          iconSize: sideIcon,
          onPressed: () {
            bump();
            ref.read(videoPlayerProvider.notifier).seekForward15();
          },
        ),
      ],
    );
  }
}

/// Двойной тап: −15 / +15. Одиночный — колбэк (показать панель и т.п.).
class VideoDoubleTapSeekLayer extends ConsumerWidget {
  const VideoDoubleTapSeekLayer({
    super.key,
    this.onTap,
    this.onSeekInteraction,
  });

  final VoidCallback? onTap;
  final VoidCallback? onSeekInteraction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onDoubleTap: () {
              onSeekInteraction?.call();
              ref.read(videoPlayerProvider.notifier).seekBack15();
            },
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onDoubleTap: () {
              onSeekInteraction?.call();
              ref.read(videoPlayerProvider.notifier).seekForward15();
            },
          ),
        ),
      ],
    );
  }
}

/// Центральный лоадер поверх видео.
class VideoLoadingOverlay extends StatelessWidget {
  const VideoLoadingOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0x66000000),
      child: Center(
        child: SizedBox(
          width: 40,
          height: 40,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
