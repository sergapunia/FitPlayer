import 'dart:async';

import 'package:fitplayer_flutter/core/domain/services/orientation_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/video_player/domain/services/video_leave_policy.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/widgets/video_seek_controls.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:media_kit_video/media_kit_video.dart';

class VideoPlayerScreen extends ConsumerStatefulWidget {
  const VideoPlayerScreen({super.key});

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  static const _hideAfter = Duration(seconds: 3);

  bool _controlsVisible = true;
  bool _keepMiniPlayer = false;
  bool _stoppedOnLeave = false;
  Timer? _hideTimer;
  late final VideoPlayerController _video;

  @override
  void initState() {
    super.initState();
    _video = ref.read(videoPlayerProvider.notifier);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    unawaited(OrientationService.allowVideoFullscreen());
    WidgetsBinding.instance.addPostFrameCallback((_) => _bumpControls());
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _stopIfLeavingWithoutMini();
    unawaited(OrientationService.lockPortrait());
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _stopIfLeavingWithoutMini() {
    if (_stoppedOnLeave) return;
    if (!shouldStopVideoWhenLeavingFullscreen(keepMiniPlayer: _keepMiniPlayer)) {
      return;
    }
    _stoppedOnLeave = true;
    unawaited(_video.stop());
  }

  void _closeVideo() {
    _keepMiniPlayer = false;
    _stopIfLeavingWithoutMini();
    if (context.mounted) context.pop();
  }

  void _minimizeToMiniPlayer() {
    _keepMiniPlayer = true;
    if (context.mounted) context.pop();
  }

  void _bumpControls({bool forceShow = true}) {
    _hideTimer?.cancel();
    if (forceShow && !_controlsVisible) {
      setState(() => _controlsVisible = true);
    } else if (forceShow) {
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
    final videoController = state.videoController;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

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

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) return;
        // Свайп iOS и системная «Назад» закрывают видео, как крестик.
        _stopIfLeavingWithoutMini();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
        top: false,
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (videoController != null)
              Center(
                child: AspectRatio(
                  aspectRatio:
                      state.aspectRatio <= 0 ? 16 / 9 : state.aspectRatio,
                  child: Video(
                    controller: videoController,
                    controls: NoVideoControls,
                    fill: Colors.black,
                  ),
                ),
              )
            else if (state.errorMessage == null)
              const ColoredBox(color: Colors.black),

            if (state.errorMessage != null)
              _ErrorOverlay(
                message: state.errorMessage!,
                onRetry: () => ref.read(videoPlayerProvider.notifier).retry(),
                onClose: _closeVideo,
              )
            else ...[
              VideoDoubleTapSeekLayer(
                onTap: _toggleControls,
                onSeekInteraction: () => _bumpControls(),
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
                        top: MediaQuery.paddingOf(context).top + AppSpacing.sm,
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            AppCircleIconButton(
                              icon: Icons.close_rounded,
                              backgroundColor: AppColors.ink.withValues(
                                alpha: 0.5,
                              ),
                              iconColor: AppColors.onPrimary,
                              size: 40,
                              iconSize: 20,
                              onPressed: _closeVideo,
                            ),
                            AppCircleIconButton(
                              icon: Icons.picture_in_picture_alt_rounded,
                              backgroundColor: AppColors.ink.withValues(
                                alpha: 0.5,
                              ),
                              iconColor: AppColors.onPrimary,
                              size: 40,
                              iconSize: 20,
                              onPressed: _minimizeToMiniPlayer,
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        bottom: bottomPad + AppSpacing.md,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            VideoTransportControls(
                              onInteraction: () => _bumpControls(),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            VideoBufferedProgressBar(
                              onInteraction: () => _bumpControls(),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    formatVideoTime(state.position),
                                    style: AppTypography.caption.copyWith(
                                      color: AppColors.onPrimary.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatVideoTime(state.duration),
                                    style: AppTypography.caption.copyWith(
                                      color: AppColors.onPrimary.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }
}

class _ErrorOverlay extends StatelessWidget {
  const _ErrorOverlay({
    required this.message,
    required this.onRetry,
    required this.onClose,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.82),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: AppColors.onPrimary,
              size: 48,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: AppColors.onPrimary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppPrimaryButton(label: 'Повторить', onPressed: onRetry),
                const SizedBox(width: AppSpacing.md),
                TextButton(
                  onPressed: onClose,
                  child: Text(
                    'Закрыть',
                    style: AppTypography.body.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
