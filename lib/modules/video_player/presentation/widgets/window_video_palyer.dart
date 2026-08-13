import 'dart:async';

import 'package:fitplayer_flutter/core/riverpod/nav_path_state.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/widgets/video_seek_controls.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

class WindowVideoPalyer extends ConsumerStatefulWidget {
  const WindowVideoPalyer({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _WindowVideoPalyerState();
}

class _WindowVideoPalyerState extends ConsumerState<WindowVideoPalyer> {
  static const _hideAfter = Duration(seconds: 3);

  bool _controlsVisible = true;
  Timer? _hideTimer;
  bool _wasVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bumpControls();
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _bumpControls() {
    _hideTimer?.cancel();
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    final playing = ref.read(videoPlayerProvider).isPlaying;
    if (!playing) return;
    _hideTimer = Timer(_hideAfter, () {
      if (!mounted) return;
      if (!ref.read(videoPlayerProvider).isPlaying) return;
      setState(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    if (_controlsVisible) {
      _hideTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _bumpControls();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(videoPlayerProvider);
    final navPath = ref.watch(navPathState);
    final videoController = state.videoController;

    final visible = videoController != null &&
        state.errorMessage == null &&
        navPath != '/videoPlayer';

    // Снова показали мини-плеер (выход из fullscreen) — перезапустить таймер.
    if (visible && !_wasVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bumpControls();
      });
    }
    _wasVisible = visible;

    if (!visible) {
      return const SizedBox.shrink();
    }

    final aspect = state.aspectRatio <= 0 ? 16 / 9 : state.aspectRatio;

    ref.listen(videoPlayerProvider.select((s) => s.isPlaying), (prev, next) {
      if (next) {
        _bumpControls();
      } else {
        _hideTimer?.cancel();
        if (!_controlsVisible) {
          setState(() => _controlsVisible = true);
        }
      }
    });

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
                    Video(
                      controller: videoController,
                      controls: NoVideoControls,
                      fill: Colors.black,
                    ),
                    VideoDoubleTapSeekLayer(
                      onTap: _toggleControls,
                      onSeekInteraction: _bumpControls,
                    ),
                    if (state.showLoader) const VideoLoadingOverlay(),
                    AnimatedOpacity(
                      opacity: _controlsVisible ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: !_controlsVisible,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Positioned(
                              top: AppSpacing.xs,
                              left: AppSpacing.xs,
                              right: AppSpacing.xs,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  AppCircleIconButton(
                                    icon: Icons.close_rounded,
                                    backgroundColor:
                                        AppColors.ink.withValues(alpha: 0.55),
                                    iconColor: AppColors.onPrimary,
                                    onPressed: () {
                                      ref
                                          .read(videoPlayerProvider.notifier)
                                          .stop();
                                    },
                                    size: 36,
                                    iconSize: 18,
                                  ),
                                  AppCircleIconButton(
                                    icon: Icons.open_in_full_rounded,
                                    backgroundColor:
                                        AppColors.ink.withValues(alpha: 0.55),
                                    iconColor: AppColors.onPrimary,
                                    onPressed: () => toVideoPlayer(context),
                                    size: 36,
                                    iconSize: 18,
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: AppSpacing.xs,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  VideoTransportControls(
                                    compact: true,
                                    onInteraction: _bumpControls,
                                  ),
                                  VideoBufferedProgressBar(
                                    compact: true,
                                    onInteraction: _bumpControls,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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
