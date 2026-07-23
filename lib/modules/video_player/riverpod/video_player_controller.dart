import 'dart:io';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:video_player/video_player.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';

class VideoPlayerState {
  final VideoPlayerController? controller;
  final Duration duration;
  final Duration position;
  final bool isPlaying;
  final bool isLoading;

  VideoPlayerState({
    this.controller,
    this.duration = Duration.zero,
    this.position = Duration.zero,
    this.isPlaying = false,
    this.isLoading = false,
  });

  VideoPlayerState copyWith({
    VideoPlayerController? controller,
    Duration? duration,
    Duration? position,
    bool? isPlaying,
    bool? isLoading,
  }) {
    return VideoPlayerState(
      controller: controller ?? this.controller,
      duration: duration ?? this.duration,
      position: position ?? this.position,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final videoPlayerProvider =
    StateNotifierProvider<VideoPlayerControllerNotifier, VideoPlayerState>(
      (ref) => VideoPlayerControllerNotifier(ref:ref),
    );

class VideoPlayerControllerNotifier extends StateNotifier<VideoPlayerState> {
  VideoPlayerController? controller;
  Ref ref;

  VideoPlayerControllerNotifier({required this.ref}) : super(VideoPlayerState());

Future<void> _stopAudioPlayer()async{
    await ref.read(audioPlayerProvider.notifier).stop();
}

  Future<void> playVideoYandex(String yandexFilePath) async {
    await _stopAudioPlayer();
    await _disposeController();

    state = state.copyWith(isLoading: true);

    Uri videoUri = await YandexDiskAPI.shared.getDirectVideoUrl(
      path: yandexFilePath,
    );
    controller = VideoPlayerController.networkUrl(videoUri);
    await controller!.initialize();
    controller!.addListener(_videoListener);
    await controller!.play();
    state = state.copyWith(
      controller: controller,
      isLoading: false,
      duration: controller!.value.duration,
      isPlaying: controller!.value.isPlaying,
      position: controller!.value.position,
    );
  }

  Future<void> playLocalVideo(String filePath) async {
    await _stopAudioPlayer();
    await _disposeController();

    state = state.copyWith(isLoading: true);

    controller = VideoPlayerController.file(File(filePath));

    await controller!.initialize();
    controller!.addListener(_videoListener);

    await controller!.play();

    state = state.copyWith(
      controller: controller,
      isLoading: false,
      duration: controller!.value.duration,
      isPlaying: controller!.value.isPlaying,
      position: controller!.value.position,
    );
  }

  void _videoListener() {
    if (controller == null) return;
    state = state.copyWith(
      position: controller!.value.position,
      isPlaying: controller!.value.isPlaying,
      duration: controller!.value.duration,
    );
  }

  Future<void> pause() async {
    if (controller != null && controller!.value.isPlaying) {
      await controller!.pause();
    }
  }

  Future<void> resume() async {
    if (controller != null && !controller!.value.isPlaying) {
      await controller!.play();
    }
  }

  Future<void> stop() async {
    if (controller != null) {
      await controller!.pause();
      await controller!.seekTo(Duration.zero);
      controller = null;
      state = VideoPlayerState();
    }
  }

  Future<void> _disposeController() async {
    if (controller != null) {
      controller!.removeListener(_videoListener);
      await controller!.dispose();
      controller = null;
      state = VideoPlayerState();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }
}
