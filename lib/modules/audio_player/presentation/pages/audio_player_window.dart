import 'dart:typed_data';

import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/presentation/widgets/inter_track_delay_ring.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/yandex_preview_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Компактная нижняя панель плеера (full-width, только верхние скругления).
class AudioPlayerWindow extends ConsumerStatefulWidget {
  const AudioPlayerWindow({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _AudioPlayerWindowState();
}

class _AudioPlayerWindowState extends ConsumerState<AudioPlayerWindow> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioPlayerProvider);
    final controller = ref.read(audioPlayerProvider.notifier);
    // Зависимость от темы — мгновенный rebuild палитры панели.
    Theme.of(context).brightness;

    if ((!state.isTrackView && !state.isLoad) || state.isExpanded) {
      return const SizedBox.shrink();
    }

    return Material(
      color: AppColors.miniPlayer,
      elevation: 0,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: InkWell(
        onTap: controller.expand,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          child: state.isLoad
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: LinearProgressIndicator(
                    color: AppColors.onMiniPlayer,
                    backgroundColor:
                        AppColors.onMiniPlayer.withValues(alpha: 0.15),
                  ),
                )
              : state.isInterTrackDelay
                  ? _delayRow(state, controller)
                  : _playingRow(state, controller),
        ),
      ),
    );
  }

  Widget _delayRow(AudioPlayerState state, AudioPlayerController controller) {
    return Row(
      children: [
        InterTrackDelayRing(
          progress: state.interTrackProgress,
          remaining: state.interTrackRemaining,
          size: 44,
          strokeWidth: 3,
          onPrimary: false,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Пауза до следующего',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: AppColors.onMiniPlayerMuted,
                ),
              ),
              Text(
                state.trackTitle.isEmpty ? 'Трек' : state.trackTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.h3.copyWith(color: AppColors.onMiniPlayer),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Пропустить паузу',
          onPressed: controller.skipInterTrackDelay,
          icon: Icon(
            Icons.skip_next_rounded,
            color: AppColors.onMiniPlayer,
          ),
        ),
        IconButton(
          onPressed: () => controller.stop(),
          icon: Icon(
            Icons.close_rounded,
            color: AppColors.onMiniPlayer,
            size: 20,
          ),
        ),
      ],
    );
  }

  Widget _playingRow(
    AudioPlayerState state,
    AudioPlayerController controller,
  ) {
    return Row(
      children: [
        _cover(state.coverUrl, state.coverBytes),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state.trackTitle.isEmpty ? 'Сейчас играет' : state.trackTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.h3.copyWith(color: AppColors.onMiniPlayer),
              ),
              Text(
                '${_fmt(state.position)} / ${_fmt(state.duration)}',
                style: AppTypography.caption.copyWith(
                  color: AppColors.onMiniPlayerMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () {
            if (state.isPlaying) {
              controller.pause();
            } else {
              controller.resume();
            }
          },
          icon: Icon(
            state.isPlaying
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            color: AppColors.onMiniPlayer,
          ),
        ),
        IconButton(
          onPressed: () => controller.stop(),
          icon: Icon(
            Icons.close_rounded,
            color: AppColors.onMiniPlayer,
            size: 20,
          ),
        ),
      ],
    );
  }

  Widget _cover(String? url, Uint8List? bytes) {
    final fallback = Icon(
      Icons.music_note_rounded,
      color: AppColors.onMiniPlayerMuted,
      size: 20,
    );
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.onMiniPlayer.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes != null && bytes.isNotEmpty
          ? Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            )
          : url != null
              ? YandexPreviewImage(url: url, fallback: fallback)
              : fallback,
    );
  }

  String _fmt(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}
