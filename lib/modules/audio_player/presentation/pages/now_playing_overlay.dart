import 'dart:typed_data';

import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/presentation/widgets/inter_track_delay_ring.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/yandex_preview_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Полноэкранный Now Playing поверх всего (включая bottom bar).
class NowPlayingOverlay extends ConsumerStatefulWidget {
  const NowPlayingOverlay({super.key});

  @override
  ConsumerState<NowPlayingOverlay> createState() => _NowPlayingOverlayState();
}

class _NowPlayingOverlayState extends ConsumerState<NowPlayingOverlay> {
  double? _sliderValue;
  bool _isUserInteracting = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioPlayerProvider);
    final controller = ref.read(audioPlayerProvider.notifier);
    final visible = state.isExpanded && state.isTrackView;
    final delay = state.isInterTrackDelay;

    if (!_isUserInteracting &&
        !delay &&
        state.duration.inMilliseconds > 0) {
      _sliderValue = state.position.inMilliseconds
          .clamp(0, state.duration.inMilliseconds)
          .toDouble();
    }

    final maxMs =
        state.duration.inMilliseconds.toDouble().clamp(1.0, double.infinity);
    final value = (_sliderValue ?? 0.0).clamp(0.0, maxMs);

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : const Offset(0, 1),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: visible ? 1 : 0,
          child: Material(
            color: AppColors.background,
            child: SafeArea(
              child: Column(
                children: [
                  AppHeaderBar(
                    title: delay ? 'Пауза между треками' : 'Сейчас играет',
                    leading: IconButton(
                      onPressed: () => controller.stop(),
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.ink,
                      tooltip: 'Закрыть',
                    ),
                    trailing: IconButton(
                      onPressed: controller.collapse,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      color: AppColors.ink,
                      tooltip: 'Свернуть',
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                      ),
                      child: Column(
                        children: [
                          const Spacer(flex: 1),
                          if (delay)
                            InterTrackDelayRing(
                              progress: state.interTrackProgress,
                              remaining: state.interTrackRemaining,
                              size: 280,
                              strokeWidth: 8,
                            )
                          else
                            _art(state.coverUrl, state.coverBytes),
                          const SizedBox(height: AppSpacing.xl),
                          Text(
                            state.trackTitle.isEmpty ? 'Трек' : state.trackTitle,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.h1,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            delay
                                ? 'Следующий трек'
                                : ((state.programLabel != null &&
                                        state.programLabel!.isNotEmpty)
                                    ? state.programLabel!
                                    : 'FitPlayer'),
                            style: AppTypography.caption.copyWith(fontSize: 15),
                          ),
                          const Spacer(flex: 1),
                          if (!delay) ...[
                            Row(
                              children: [
                                Text(
                                  _fmt(state.position),
                                  style: AppTypography.caption,
                                ),
                                const Spacer(),
                                Text(
                                  _fmt(state.duration),
                                  style: AppTypography.caption,
                                ),
                              ],
                            ),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                                activeTrackColor: AppColors.ink,
                                inactiveTrackColor: AppColors.softFill,
                                thumbColor: AppColors.ink,
                              ),
                              child: Slider(
                                min: 0,
                                max: maxMs,
                                value: value,
                                onChanged: (v) {
                                  setState(() {
                                    _isUserInteracting = true;
                                    _sliderValue = v;
                                  });
                                },
                                onChangeEnd: (v) {
                                  setState(() {
                                    _isUserInteracting = false;
                                    _sliderValue = v;
                                  });
                                  controller.seek(
                                    Duration(milliseconds: v.toInt()),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                IconButton(
                                  onPressed: controller.toggleShuffle,
                                  icon: Icon(
                                    Icons.shuffle_rounded,
                                    color: state.isShuffle
                                        ? AppColors.ink
                                        : AppColors.secondaryText,
                                  ),
                                  tooltip: 'Перемешать',
                                ),
                                IconButton(
                                  onPressed: controller.playPrevious,
                                  icon: const Icon(
                                    Icons.skip_previous_rounded,
                                    size: 32,
                                  ),
                                  color: AppColors.ink,
                                ),
                                AppCircleIconButton(
                                  icon: state.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  onPressed: () {
                                    if (state.isPlaying) {
                                      controller.pause();
                                    } else {
                                      controller.resume();
                                    }
                                  },
                                  backgroundColor: AppColors.primary,
                                  iconColor: AppColors.onPrimary,
                                  elevated: true,
                                  size: 72,
                                  iconSize: 36,
                                ),
                                IconButton(
                                  onPressed: controller.playNext,
                                  icon: const Icon(
                                    Icons.skip_next_rounded,
                                    size: 32,
                                  ),
                                  color: AppColors.ink,
                                ),
                                _LoopButton(
                                  mode: state.loopMode,
                                  onPressed: controller.cycleLoopMode,
                                ),
                              ],
                            ),
                          ] else ...[
                            const SizedBox(height: AppSpacing.md),
                            AppCircleIconButton(
                              icon: Icons.skip_next_rounded,
                              onPressed: controller.skipInterTrackDelay,
                              backgroundColor: AppColors.primary,
                              iconColor: AppColors.onPrimary,
                              elevated: true,
                              size: 80,
                              iconSize: 40,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Пропустить паузу',
                              style: AppTypography.caption,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xxl),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _art(String? url, Uint8List? bytes) {
    final fallback = Icon(
      Icons.music_note_rounded,
      size: 64,
      color: AppColors.secondaryText,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.softFill,
            borderRadius: AppRadii.artRadius,
            boxShadow: AppShadows.art,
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
        ),
      ),
    );
  }

  String _fmt(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}

class _LoopButton extends StatelessWidget {
  const _LoopButton({required this.mode, required this.onPressed});

  final LoopMode mode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final active = mode != LoopMode.off;
    final icon = mode == LoopMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;

    return IconButton(
      onPressed: onPressed,
      tooltip: switch (mode) {
        LoopMode.off => 'Зациклить плейлист',
        LoopMode.all => 'Зациклить трек',
        LoopMode.one => 'Выключить повтор',
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            icon,
            color: active ? AppColors.ink : AppColors.secondaryText,
          ),
          if (mode == LoopMode.one)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                width: 12,
                height: 12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '1',
                  style: TextStyle(
                    color: AppColors.onPrimary,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
