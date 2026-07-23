import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

class VideoPlayerScreen extends ConsumerWidget {
  const VideoPlayerScreen({Key? key}) : super(key: key);

  String formatDuration(Duration position) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = position.inHours;
    final minutes = position.inMinutes.remainder(60);
    final seconds = position.inSeconds.remainder(60);
    if (hours > 0) {
      return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
    } else {
      return '${twoDigits(minutes)}:${twoDigits(seconds)}';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    VideoPlayerState state = ref.watch(videoPlayerProvider);
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.controller == null) {
      return const Center(child: Text('Видео не загружено'));
    }

    final controller = state.controller!;
    final aspectRatio = controller.value.aspectRatio;
    final position = controller.value.position;
    final duration = controller.value.duration;

    return Material(
      color: Colors.transparent,
      child: PopScope(
        onPopInvoked: (didPop) {
          toYandexMain(context);
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            double maxWidth = constraints.maxWidth;
            double maxHeight = constraints.maxHeight;
            double fittedHeight = maxWidth / aspectRatio;
            double height =
                fittedHeight <= maxHeight ? fittedHeight : maxHeight;
            double width = height * aspectRatio;

            return Center(
              child: SizedBox(
                width: width,
                // height: height + 200,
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
                            Visibility(
                              visible: !state.isPlaying,
                              child: Icon(
                                Icons.play_arrow,
                                color: Colors.white,
                                size: 60,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Индикатор прогресса + время
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: Row(
                        children: [
                          Text(
                            formatDuration(position),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 8,
                                ),
                                thumbColor: Colors.blueAccent,
                                activeTrackColor: Colors.blue,
                                inactiveTrackColor: Colors.grey,
                              ),
                              child: Slider(
                                min: 0,
                                max: duration.inMilliseconds.toDouble(),
                                value:
                                    position.inMilliseconds
                                        .clamp(0, duration.inMilliseconds)
                                        .toDouble(),
                                onChanged: (value) {
                                  controller.seekTo(
                                    Duration(milliseconds: value.toInt()),
                                  );
                                },
                              ),
                            ),
                          ),
                          Text(
                            formatDuration(duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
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
      ),
    );
  }
}
