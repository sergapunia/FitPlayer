import 'dart:async';
import 'dart:io';

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

enum _VideoSourceKind { yandex, local }

class VideoPlayerState {
  final VideoController? videoController;
  final bool isLoading;
  final bool isBuffering;
  final bool isPlaying;
  final Duration duration;
  final Duration position;
  /// Уже подгруженный кусок (как buffered на YouTube).
  final Duration buffer;
  final double aspectRatio;
  final String? errorMessage;

  VideoPlayerState({
    this.videoController,
    this.isLoading = false,
    this.isBuffering = false,
    this.isPlaying = false,
    this.duration = Duration.zero,
    this.position = Duration.zero,
    this.buffer = Duration.zero,
    this.aspectRatio = 16 / 9,
    this.errorMessage,
  });

  VideoPlayerState copyWith({
    VideoController? videoController,
    bool clearVideoController = false,
    bool? isLoading,
    bool? isBuffering,
    bool? isPlaying,
    Duration? duration,
    Duration? position,
    Duration? buffer,
    double? aspectRatio,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return VideoPlayerState(
      videoController:
          clearVideoController
              ? null
              : (videoController ?? this.videoController),
      isLoading: isLoading ?? this.isLoading,
      isBuffering: isBuffering ?? this.isBuffering,
      isPlaying: isPlaying ?? this.isPlaying,
      duration: duration ?? this.duration,
      position: position ?? this.position,
      buffer: buffer ?? this.buffer,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  /// Лоадер при старте / пока нет кадра.
  bool get showLoader => isLoading;
}

final videoPlayerProvider =
    StateNotifierProvider<VideoPlayerController, VideoPlayerState>(
  (ref) => VideoPlayerController(ref: ref),
);

class VideoPlayerController extends StateNotifier<VideoPlayerState> {
  VideoPlayerController({required this.ref}) : super(VideoPlayerState());

  static const _softwareDecodePref = 'video_force_software_decode';

  final Ref ref;
  Player? _player;
  final List<StreamSubscription<dynamic>> _subs = [];
  _VideoSourceKind? _sourceKind;
  String? _sourcePath;
  int _playGen = 0;
  bool _usingSoftwareDecode = false;

  Future<void> _stopAudioPlayer() async {
    try {
      await ref.read(audioPlayerProvider.notifier).stop();
    } catch (_) {}
  }

  Future<void> playVideoYandex(String path) async {
    _sourceKind = _VideoSourceKind.yandex;
    _sourcePath = path;
    await _play(() async {
      final uri = await CloudStorageRepository.shared.getDirectVideoUrl(path: path);
      final headers = CloudStorageRepository.shared.authHeadersForUrl(uri.toString());
      return Media(uri.toString(), httpHeaders: headers);
    });
  }

  Future<void> playLocalVideo(String filePath) async {
    _sourceKind = _VideoSourceKind.local;
    _sourcePath = filePath;
    await _play(() async {
      final file = File(filePath);
      if (!await file.exists()) {
        throw StateError('Локальный файл не найден: $filePath');
      }
      return Media(file.uri.toString());
    });
  }

  Future<void> retry() async {
    final kind = _sourceKind;
    final path = _sourcePath;
    if (kind == null || path == null || path.isEmpty) return;
    if (kind == _VideoSourceKind.yandex) {
      await playVideoYandex(path);
    } else {
      await playLocalVideo(path);
    }
  }

  bool _preferSoftwareDecode() {
    if (!Platform.isAndroid) return false;
    return SharedService.pref.getBool(_softwareDecodePref) ?? false;
  }

  void _rememberSoftwareDecode() {
    if (!Platform.isAndroid) return;
    SharedService.pref.setBool(_softwareDecodePref, true);
  }

  bool _isHardwareDecodeError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('mediacodec') ||
        text.contains('videoerror') ||
        text.contains('hwdec') ||
        text.contains('hevc') ||
        text.contains('hvc1') ||
        text.contains('codec') ||
        text.contains('decode');
  }

  VideoControllerConfiguration _videoConfig({required bool software}) {
    if (software) {
      return const VideoControllerConfiguration(
        enableHardwareAcceleration: false,
        hwdec: 'no',
      );
    }
    return VideoControllerConfiguration(
      enableHardwareAcceleration: true,
      hwdec: Platform.isAndroid ? 'auto-safe' : 'auto',
    );
  }

  Future<void> _play(
    Future<Media> Function() mediaFactory, {
    bool software = false,
  }) async {
    final useSoftware = software || _preferSoftwareDecode();
    _usingSoftwareDecode = useSoftware;
    final gen = ++_playGen;

    await _stopAudioPlayer();
    await _disposePlayer();

    state = state.copyWith(
      isLoading: true,
      isBuffering: true,
      clearErrorMessage: true,
      clearVideoController: true,
      buffer: Duration.zero,
      position: Duration.zero,
      duration: Duration.zero,
    );

    try {
      final media = await mediaFactory();
      if (gen != _playGen) return;
      final player = Player(
        configuration: const PlayerConfiguration(
          title: 'FitPlayer',
          bufferSize: 32 * 1024 * 1024,
        ),
      );
      final videoController = VideoController(
        player,
        configuration: _videoConfig(software: useSoftware),
      );

      _player = player;
      _attachStreams(player, gen: gen, mediaFactory: mediaFactory);

      log(
        useSoftware
            ? 'Video decoder: software'
            : 'Video decoder: hardware',
        name: 'video',
      );
      await player.open(media, play: true);

      // Video сразу под лоадером — кадр появится, как только декодер готов.
      if (!mounted) return;
      state = state.copyWith(
        videoController: videoController,
        isLoading: true,
        isBuffering: player.state.buffering,
        duration: player.state.duration,
        position: player.state.position,
        buffer: player.state.buffer,
        isPlaying: player.state.playing,
        clearErrorMessage: true,
      );

      await _waitUntilReady(player);
      if (!mounted || gen != _playGen) return;
      if (state.errorMessage != null) return;

      final w = player.state.width ?? 0;
      final h = player.state.height ?? 0;
      final aspect = (w > 0 && h > 0) ? w / h : 16 / 9;

      state = state.copyWith(
        videoController: videoController,
        isLoading: false,
        isBuffering: player.state.buffering,
        clearErrorMessage: true,
        duration: player.state.duration,
        position: player.state.position,
        buffer: player.state.buffer,
        isPlaying: player.state.playing,
        aspectRatio: aspect,
      );
    } catch (e, st) {
      if (gen != _playGen) return;
      log('Video play failed: $e', error: e, stackTrace: st);
      if (!useSoftware && _isHardwareDecodeError(e)) {
        _rememberSoftwareDecode();
        log('Retry video with software decoder', name: 'video');
        await _play(mediaFactory, software: true);
        return;
      }
      await _disposePlayer();
      if (!mounted) return;
      state = state.copyWith(
        clearVideoController: true,
        isLoading: false,
        isBuffering: false,
        isPlaying: false,
        errorMessage: _userMessage(e),
      );
    }
  }

  Future<void> _waitUntilReady(Player player) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(deadline)) {
      if (!mounted || _player != player) return;
      if (state.errorMessage != null) return;

      final w = player.state.width ?? 0;
      final h = player.state.height ?? 0;
      final hasFrame = w > 0 && h > 0;
      final hasDuration = player.state.duration > Duration.zero;
      final notBuffering = !player.state.buffering;

      if (hasFrame || (hasDuration && notBuffering && player.state.playing)) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
  }

  void _attachStreams(
    Player player, {
    required int gen,
    required Future<Media> Function() mediaFactory,
  }) {
    _subs.add(
      player.stream.position.listen((position) {
        if (!mounted || gen != _playGen) return;
        state = state.copyWith(position: position);
      }),
    );
    _subs.add(
      player.stream.duration.listen((duration) {
        if (!mounted || gen != _playGen) return;
        state = state.copyWith(duration: duration);
      }),
    );
    _subs.add(
      player.stream.buffer.listen((buffer) {
        if (!mounted || gen != _playGen) return;
        state = state.copyWith(buffer: buffer);
      }),
    );
    _subs.add(
      player.stream.buffering.listen((buffering) {
        if (!mounted || gen != _playGen) return;
        state = state.copyWith(isBuffering: buffering);
      }),
    );
    _subs.add(
      player.stream.playing.listen((playing) {
        if (!mounted || gen != _playGen) return;
        state = state.copyWith(isPlaying: playing);
      }),
    );
    _subs.add(
      player.stream.width.listen((_) {
        if (!mounted || gen != _playGen || _player == null) return;
        final w = _player!.state.width ?? 0;
        final h = _player!.state.height ?? 0;
        if (w > 0 && h > 0) {
          state = state.copyWith(aspectRatio: w / h);
        }
      }),
    );
    _subs.add(
      player.stream.error.listen((error) async {
        if (error.trim().isEmpty) return;
        if (gen != _playGen) return;
        log('Video runtime error: $error');
        if (!_usingSoftwareDecode && _isHardwareDecodeError(error)) {
          _rememberSoftwareDecode();
          log('Retry video with software decoder', name: 'video');
          await _play(mediaFactory, software: true);
          return;
        }
        await _disposePlayer();
        if (!mounted || gen != _playGen) return;
        state = state.copyWith(
          clearVideoController: true,
          isLoading: false,
          isBuffering: false,
          isPlaying: false,
          errorMessage: _userMessage(error),
        );
      }),
    );
  }

  String _userMessage(Object e) {
    final text = e.toString();
    if (text.contains('MediaCodec') ||
        text.contains('VideoError') ||
        text.contains('codec') ||
        text.contains('decode')) {
      return 'Не удалось декодировать видео на этом устройстве. '
          'Попробуйте ещё раз или напишите в поддержку.';
    }
    if (text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('offline') ||
        text.contains('timed out') ||
        text.contains('TimeoutException') ||
        text.contains('network')) {
      return 'Не удалось загрузить видео. Проверьте интернет и повторите.';
    }
    if (text.contains('не найден') || text.contains('not found')) {
      return 'Файл видео не найден. Скачайте снова.';
    }
    return 'Не удалось открыть видео. Попробуйте ещё раз.';
  }

  Future<void> pause() async {
    await _player?.pause();
  }

  Future<void> resume() async {
    await _player?.play();
  }

  Future<void> togglePlay() async {
    final p = _player;
    if (p == null) return;
    if (p.state.playing) {
      await p.pause();
    } else {
      await p.play();
    }
  }

  Future<void> seek(Duration position) async {
    await _player?.seek(position);
  }

  Future<void> seekBy(Duration delta) async {
    final p = _player;
    if (p == null) return;
    final current = p.state.position;
    final total = p.state.duration;
    var nextMs = current.inMilliseconds + delta.inMilliseconds;
    if (nextMs < 0) nextMs = 0;
    if (total > Duration.zero && nextMs > total.inMilliseconds) {
      nextMs = total.inMilliseconds;
    }
    await p.seek(Duration(milliseconds: nextMs));
  }

  Future<void> seekBack15() => seekBy(const Duration(seconds: -15));

  Future<void> seekForward15() => seekBy(const Duration(seconds: 15));

  Future<void> stop() async {
    await _disposePlayer();
    if (!mounted) return;
    state = VideoPlayerState();
  }

  Future<void> _disposePlayer() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    final player = _player;
    _player = null;
    if (player != null) {
      try {
        await player.dispose();
      } catch (e) {
        log('Video dispose skipped: $e');
      }
    }
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    final player = _player;
    _player = null;
    player?.dispose();
    super.dispose();
  }
}
