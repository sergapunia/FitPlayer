import 'package:fitplayer_flutter/core/riverpod/nav_path_state.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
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
    Size screen = MediaQuery.of(context).size;
    VideoPlayerState state = ref.watch(videoPlayerProvider);
    String navPath = ref.watch(navPathState);
    return state.controller == null || navPath == "/videoPlayer"
        ? SizedBox.shrink()
        : Container(
          height: screen.width / 2,
          width: screen.width / 2,
          child: Stack(
            children: [
              VideoPlayer(state.controller!),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      toVideoPlayer(context);
                    },
                    icon: Icon(Icons.expand_sharp, color: Colors.white),
                  ),
                  IconButton(
                    onPressed: () {
                      ref.read(videoPlayerProvider.notifier).stop();
                    },
                    icon: Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        );
  }
}
