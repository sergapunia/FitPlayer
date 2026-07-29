import 'package:fitplayer_flutter/core/riverpod/nav_path_state.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

class WindowVideoPalyer extends ConsumerStatefulWidget {
  const WindowVideoPalyer({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _WindowVideoPalyerState();
}

class _WindowVideoPalyerState extends ConsumerState<WindowVideoPalyer> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(videoPlayerProvider);
    final navPath = ref.watch(navPathState);
    final controller = state.controller;

    if (controller == null || navPath == '/videoPlayer') {
      return const SizedBox.shrink();
    }

    final aspect = controller.value.aspectRatio <= 0
        ? 16 / 9
        : controller.value.aspectRatio;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.sm,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = width / aspect;

            return Material(
              color: Colors.black,
              elevation: 6,
              borderRadius: AppRadii.card,
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VideoPlayer(controller),
                    Positioned(
                      top: AppSpacing.xs,
                      left: AppSpacing.xs,
                      right: AppSpacing.xs,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          AppCircleIconButton(
                            icon: Icons.close_rounded,
                            backgroundColor:
                                AppColors.ink.withValues(alpha: 0.55),
                            iconColor: AppColors.onPrimary,
                            onPressed: () {
                              ref.read(videoPlayerProvider.notifier).stop();
                            },
                            size: 40,
                            iconSize: 20,
                          ),
                          AppCircleIconButton(
                            icon: Icons.open_in_full_rounded,
                            backgroundColor:
                                AppColors.ink.withValues(alpha: 0.55),
                            iconColor: AppColors.onPrimary,
                            onPressed: () => toVideoPlayer(context),
                            size: 40,
                            iconSize: 20,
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
      ),
    );
  }
}
