import 'dart:async';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:just_audio/just_audio.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';

final audioPlayerProvider =
    StateNotifierProvider<AudioPlayerController, AudioPlayerState>(
      (ref) => AudioPlayerController(ref: ref),
    );

class AudioPlayerController extends StateNotifier<AudioPlayerState> {
  final AudioPlayer _player = AudioPlayer();
  Ref ref;
  List<TrackToPlayModel> _playlist = [];
  int _currentIndex = 0;
  StreamSubscription<int?>? _currentIndexSub;

  AudioPlayerController({required this.ref}) : super(AudioPlayerState()) {
    _player.playerStateStream.listen((playerState) {
      state = state.copyWith(isPlaying: playerState.playing);
    });

    _player.durationStream.listen((duration) {
      if (duration != null) {
        state = state.copyWith(duration: duration);
      }
    });

    _player.positionStream.listen((position) {
      state = state.copyWith(position: position);
    });
    _currentIndexSub = _player.currentIndexStream.listen((index) {
      if (index != null) {
        _currentIndex = index;
        if (_playlist.isNotEmpty && index >= 0 && index < _playlist.length) {
          state = state.copyWith(trackTitle: _playlist[index].title);
        }
      }
    });
    _player.setLoopMode(LoopMode.all);
  }

  Future<void> _stopVideoPlayer() async {
    await ref.read(videoPlayerProvider.notifier).stop();
  }

  Future<void> playAudiosForYandexDir(
    List<DiskResource> resources,
    int indexFirst,
  ) async {
    await _stopVideoPlayer();
    state = state.copyWith(isLoad: true);
    _playlist = await _generateTracksFromYandex(resources);
    await _playPlaylist(indexFirst);
  }

  Future<void> playAudiosForLocalDir(
    List<LocalFileInfo> files,
    int indexFirst,
  ) async {
    await _stopVideoPlayer();
    state = state.copyWith(isLoad: true);
    _playlist = await _generateTracksFromLocal(files);
    await _playPlaylist(indexFirst);
  }

  Future<void> _playPlaylist(int startIndex) async {
    if (_playlist.isEmpty) return;
    final sources = <AudioSource>[];
    for (var track in _playlist) {
      if (track.isLocal) {
        sources.add(AudioSource.file(track.path));
      } else {
        final url = await YandexDiskAPI.shared.getDirectVideoUrl(
          path: track.path,
        );
        sources.add(AudioSource.uri(url));
      }
    }
    final playlistSrc = ConcatenatingAudioSource(children: sources);

    await _player.setAudioSource(
      playlistSrc,
      initialIndex: startIndex,
      initialPosition: Duration.zero,
    );
    state = state.copyWith(
      trackTitle: _playlist[startIndex].title,
      position: Duration.zero,
      isTrackView: true,
      isLoad: false,
    );
    _player.play();
  }

  Future<List<TrackToPlayModel>> _generateTracksFromYandex(
    List<DiskResource> resources,
  ) async {
    return Future.wait(resources.map(_getTrackYandex));
  }

  Future<List<TrackToPlayModel>> _generateTracksFromLocal(
    List<LocalFileInfo> files,
  ) async {
    return Future.wait(files.map(_getTrackLocal));
  }

  Future<TrackToPlayModel> _getTrackLocal(LocalFileInfo loc) async {
    return TrackToPlayModel(title: loc.name, path: loc.path, isLocal: true);
  }

  Future<TrackToPlayModel> _getTrackYandex(DiskResource r) async {
    LocalFileInfo? loc = await ref
        .read(localFilesProvider.notifier)
        .getLocalFileInfoIfExists(r.path, r.type == "dir");
    return TrackToPlayModel(
      title: loc?.name ?? r.name,
      path: loc?.path ?? r.path,
      isLocal: loc != null,
    );
  }

  Future<void> playNext() async {
    await _player.seekToNext();
  }

  Future<void> playPrevious() async {
    await _player.seekToPrevious();
  }

  Future<void> stop() async {
    await _player.stop();
    state = state.copyWith(
      isTrackView: false,
      trackTitle: '',
      position: Duration.zero,
      isPlaying: false,
    );
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> resume() async {
    await _player.play();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  @override
  void dispose() {
    _currentIndexSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}

class AudioPlayerState {
  final String trackTitle;
  final Duration duration;
  final Duration position;
  final bool isPlaying;
  final bool isTrackView;
  final bool isLoad;

  AudioPlayerState({
    this.isLoad = false,
    this.trackTitle = '',
    this.duration = Duration.zero,
    this.position = Duration.zero,
    this.isPlaying = false,
    this.isTrackView = false,
  });

  AudioPlayerState copyWith({
    bool? isLoad,
    String? trackTitle,
    Duration? duration,
    Duration? position,
    bool? isPlaying,
    bool? isTrackView,
  }) {
    return AudioPlayerState(
      isLoad: isLoad ?? this.isLoad,
      trackTitle: trackTitle ?? this.trackTitle,
      duration: duration ?? this.duration,
      position: position ?? this.position,
      isPlaying: isPlaying ?? this.isPlaying,
      isTrackView: isTrackView ?? this.isTrackView,
    );
  }
}

class TrackToPlayModel {
  final String title;
  final String path;
  final bool isLocal;
  TrackToPlayModel({
    required this.title,
    required this.path,
    required this.isLocal,
  });
}
