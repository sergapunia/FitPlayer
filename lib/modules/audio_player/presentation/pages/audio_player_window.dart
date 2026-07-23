import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudioPlayerWindow extends ConsumerStatefulWidget {
  const AudioPlayerWindow({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _AudioPlayerWindowState();
}

class _AudioPlayerWindowState extends ConsumerState<AudioPlayerWindow> {
  double? _sliderValue;
  bool _isUserInteracting = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioPlayerProvider);
    final controller = ref.read(audioPlayerProvider.notifier);
    if (!_isUserInteracting && state.duration.inMilliseconds > 0) {
      _sliderValue =
          state.position.inMilliseconds.clamp(
            0,
            state.duration.inMilliseconds,
          ) *
          1.0;
    }

    return state.isTrackView || state.isLoad
        ? Container(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          margin: EdgeInsets.only(left: 8, right: 8, bottom: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.amber.shade700,
          ),
          child:
              state.isLoad
                  ? Center(
                    child: LinearProgressIndicator(
                      color: Colors.amber.shade700,
                    ),
                  )
                  : Column(
                    children: [
                      Row(
                        children: [
                          if (state.trackTitle.isNotEmpty)
                            Expanded(
                              child: Text(
                                state.trackTitle,
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          IconButton(
                            onPressed: () {
                              ref.read(audioPlayerProvider.notifier).stop();
                            },
                            icon: Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                      timeWidget(state),
                      sliderDuration(state, controller),
                      rowControllers(state, controller),
                    ],
                  ),
        )
        : SizedBox.shrink();
  }

  Widget timeWidget(AudioPlayerState state) {
    return Text(
      "${formatDuration(state.position)}-${formatDuration(state.duration)}",
    );
  }

  String formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  Widget rowControllers(
    AudioPlayerState state,
    AudioPlayerController controller,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () {
            ref.read(audioPlayerProvider.notifier).playPrevious();
          },
          icon: Icon(Icons.skip_previous),
        ),
        IconButton(
          icon: Icon(state.isPlaying ? Icons.pause : Icons.play_arrow),
          onPressed: () {
            if (state.isPlaying) {
              controller.pause();
            } else {
              controller.resume();
            }
          },
        ),
        IconButton(
          onPressed: () {
            ref.read(audioPlayerProvider.notifier).playNext();
          },
          icon: Icon(Icons.skip_next),
        ),
      ],
    );
  }

  Widget sliderDuration(
    AudioPlayerState state,
    AudioPlayerController controller,
  ) {
    return Slider(
      thumbColor: Colors.white,
      activeColor: Colors.white,
      inactiveColor: Colors.grey.withAlpha(150),
      min: 0,
      max: state.duration.inMilliseconds.toDouble(),
      value: (_sliderValue ?? 0).clamp(
        0.0,
        state.duration.inMilliseconds.toDouble(),
      ),
      onChanged: (value) {
        setState(() {
          _isUserInteracting = true;
          _sliderValue = value;
        });
      },
      onChangeEnd: (value) {
        setState(() {
          _isUserInteracting = false;
          _sliderValue = value;
        });
        controller.seek(Duration(milliseconds: value.toInt()));
      },
    );
  }
}
