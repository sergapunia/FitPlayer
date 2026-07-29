import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

class VideoPlayerScreen extends ConsumerWidget {
  const VideoPlayerScreen({super.key});

  String formatDuration(Duration position) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = position.inHours;
    final minutes = position.inMinutes.remainder(60);
    final seconds = position.inSeconds.remainder(60);
    if (hours > 0) {
      return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
    }
    return '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(videoPlayerProvider);
    if (state.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.controller == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: AppEmptyState(message: 'Видео не загружено'),
      );
    }

    final controller = state.controller!;
    final aspectRatio =
        controller.value.aspectRatio <= 0 ? 16 / 9 : controller.value.aspectRatio;
    final position = controller.value.position;
    final duration = controller.value.duration;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) toYandexMain(context);
          },
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final maxWidth = constraints.maxWidth;
                  final maxHeight = constraints.maxHeight;
                  var height = maxWidth / aspectRatio;
                  var width = maxWidth;
                  if (height > maxHeight) {
                    height = maxHeight;
                    width = height * aspectRatio;
                  }

                  return Center(
                    child: SizedBox(
                      width: width,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () {
                              if (state.isPlaying) {
                                controller.pause();
                              } else {
                                controller.play();
                              }
                            },
                            child: SizedBox(
                              width: width,
                              height: height,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  VideoPlayer(controller),
                                  if (!state.isPlaying)
                                    Icon(
                                      Icons.play_arrow_rounded,
                                      color: AppColors.onPrimary,
                                      size: 64,
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  formatDuration(position),
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 4,
                                      thumbShape:
                                          const RoundSliderThumbShape(
                                        enabledThumbRadius: 8,
                                      ),
                                      thumbColor: AppColors.onPrimary,
                                      activeTrackColor: AppColors.onPrimary,
                                      inactiveTrackColor:
                                          AppColors.secondaryText,
                                    ),
                                    child: Slider(
                                      min: 0,
                                      max: duration.inMilliseconds
                                          .toDouble()
                                          .clamp(1, double.infinity),
                                      value: position.inMilliseconds
                                          .clamp(0, duration.inMilliseconds)
                                          .toDouble(),
                                      onChanged: (value) {
                                        controller.seekTo(
                                          Duration(
                                            milliseconds: value.toInt(),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                Text(
                                  formatDuration(duration),
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                top: AppSpacing.xs,
                left: AppSpacing.sm,
                right: AppSpacing.sm,
                child: Row(
                  children: [
                    AppCircleIconButton(
                      icon: Icons.close_rounded,
                      backgroundColor: AppColors.ink.withValues(alpha: 0.55),
                      iconColor: AppColors.onPrimary,
                      onPressed: () async {
                        await ref.read(videoPlayerProvider.notifier).stop();
                        if (context.mounted) toYandexMain(context);
                      },
                      size: 44,
                      iconSize: 22,
                    ),
                    const Spacer(),
                    AppCircleIconButton(
                      icon: Icons.keyboard_arrow_down_rounded,
                      backgroundColor: AppColors.ink.withValues(alpha: 0.55),
                      iconColor: AppColors.onPrimary,
                      onPressed: () => toYandexMain(context),
                      size: 44,
                      iconSize: 28,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
