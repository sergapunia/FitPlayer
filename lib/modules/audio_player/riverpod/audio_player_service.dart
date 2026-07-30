import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/track_delay_provider.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/program_label_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:just_audio/just_audio.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final audioPlayerProvider =
    StateNotifierProvider<AudioPlayerController, AudioPlayerState>(
      (ref) => AudioPlayerController(ref: ref),
    );

class AudioPlayerController extends StateNotifier<AudioPlayerState> {
  final AudioPlayer _player = AudioPlayer();
  Ref ref;
  List<TrackToPlayModel> _playlist = [];
  Timer? _gapTicker;
  Timer? _fadeTicker;
  int _fadeGen = 0;
  bool _fadingOutTail = false;
  int? _lastUiIndex;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<PositionDiscontinuity>? _discontinuitySub;
  bool _startingGap = false;

  /// Длительность мягкого схода/нарастания громкости.
  static const Duration _fadeDuration = Duration(milliseconds: 2800);

  AudioPlayerController({required this.ref}) : super(AudioPlayerState()) {
    _playerStateSub = _player.playerStateStream.listen((playerState) {
      if (state.isInterTrackDelay) return;
      state = state.copyWith(isPlaying: playerState.playing);
    });

    _durationSub = _player.durationStream.listen((duration) {
      if (duration != null && !state.isInterTrackDelay) {
        state = state.copyWith(duration: duration);
      }
    });

    _positionSub = _player.positionStream.listen((position) {
      if (!state.isInterTrackDelay) {
        state = state.copyWith(position: position);
        _updateCrossfadeOut(position);
      }
    });

    _currentIndexSub = _player.currentIndexStream.listen((index) {
      if (index == null) return;
      final indexChanged = _lastUiIndex != null && _lastUiIndex != index;
      _syncUiFromIndex(index);
      _lastUiIndex = index;
      if (indexChanged && !state.isInterTrackDelay) {
        // Новый трек без паузы — мягкий fade-in (кроссфейд).
        unawaited(_fadeIn());
      }
    });

    // Автопереход трека (не seek) — пауза между треками.
    // seekToNext с экрана блокировки идёт как seek → без задержки.
    _discontinuitySub = _player.positionDiscontinuityStream.listen((event) {
      if (event.reason != PositionDiscontinuityReason.autoAdvance) return;
      if (_startingGap || state.isInterTrackDelay) return;
      final delay = ref.read(trackDelayProvider);
      if (delay <= Duration.zero) return;
      unawaited(_beginInterTrackDelay(delay));
    });

    _player.setLoopMode(LoopMode.all);
  }

  bool get _delayEnabled => ref.read(trackDelayProvider) > Duration.zero;

  void _cancelFade() {
    _fadeTicker?.cancel();
    _fadeTicker = null;
    _fadeGen++;
  }

  Future<void> _setVolume(double v) async {
    try {
      await _player.setVolume(v.clamp(0.0, 1.0));
    } catch (_) {}
  }

  /// В конце трека (только если задержка выкл.) плавно гасим громкость.
  void _updateCrossfadeOut(Duration position) {
    if (_delayEnabled || state.isInterTrackDelay || !state.isPlaying) return;
    final duration = state.duration;
    if (duration <= _fadeDuration) return;

    final remaining = duration - position;
    if (remaining > _fadeDuration) {
      if (_fadingOutTail) {
        _fadingOutTail = false;
        unawaited(_setVolume(1));
      }
      return;
    }
    if (remaining <= Duration.zero) return;

    _fadingOutTail = true;
    final t = remaining.inMilliseconds / _fadeDuration.inMilliseconds;
    unawaited(_setVolume(t));
  }

  /// Мягкий старт следующего трека: 0 → 1.
  Future<void> _fadeIn() async {
    _cancelFade();
    _fadingOutTail = false;
    final gen = _fadeGen;
    await _setVolume(0);
    final steps = 28;
    final stepMs = (_fadeDuration.inMilliseconds / steps).round().clamp(20, 120);
    var step = 0;
    _fadeTicker = Timer.periodic(Duration(milliseconds: stepMs), (t) {
      if (gen != _fadeGen) {
        t.cancel();
        return;
      }
      step++;
      final v = (step / steps).clamp(0.0, 1.0);
      unawaited(_setVolume(v));
      if (step >= steps) {
        t.cancel();
        _fadeTicker = null;
      }
    });
  }

  void _syncUiFromIndex(int index) {
    if (_playlist.isEmpty || index < 0 || index >= _playlist.length) return;
    final track = _playlist[index];
    if (state.isInterTrackDelay) {
      // Во время паузы показываем следующий трек.
      state = state.copyWith(
        trackTitle: track.title,
        programLabel: track.programLabel,
        coverUrl: track.coverUrl,
        coverBytes: track.coverBytes,
      );
      return;
    }
    state = state.copyWith(
      trackTitle: track.title,
      programLabel: track.programLabel,
      coverUrl: track.coverUrl,
      coverBytes: track.coverBytes,
    );
  }

  Future<void> _stopVideoPlayer() async {
    await ref.read(videoPlayerProvider.notifier).stop();
  }

  Future<void> playAudiosForYandexDir(
    List<DiskResource> resources,
    int indexFirst,
  ) async {
    await _stopVideoPlayer();
    final audioOnly = resources
        .where(
          (r) =>
              r.type != 'dir' &&
              ChekTypeFilesService.chekTypeFileFromName(r.name) ==
                  TypeFile.audio,
        )
        .toList();
    if (audioOnly.isEmpty) return;

    var start = 0;
    if (indexFirst >= 0 && indexFirst < resources.length) {
      final tapped = resources[indexFirst];
      final mapped = audioOnly.indexWhere((r) => r.path == tapped.path);
      if (mapped >= 0) start = mapped;
    }

    state = state.copyWith(isLoad: true, isExpanded: false);
    await _cancelGap();
    _playlist = await _generateTracksFromYandex(audioOnly);
    await _playPlaylist(start);
  }

  Future<void> playAudiosForLocalDir(
    List<LocalFileInfo> files,
    int indexFirst,
  ) async {
    await _stopVideoPlayer();
    final audioOnly = files
        .where(
          (f) =>
              !f.isDerictory &&
              ChekTypeFilesService.chekTypeFileFromName(f.name) ==
                  TypeFile.audio,
        )
        .toList();
    if (audioOnly.isEmpty) return;

    var start = 0;
    if (indexFirst >= 0 && indexFirst < files.length) {
      final tapped = files[indexFirst];
      final mapped = audioOnly.indexWhere((f) => f.path == tapped.path);
      if (mapped >= 0) start = mapped;
    }

    state = state.copyWith(isLoad: true, isExpanded: false);
    await _cancelGap();
    _playlist = await _generateTracksFromLocal(audioOnly);
    await _playPlaylist(start);
  }

  Future<Uri?> _writeTempCover(int key, Uint8List bytes) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'fitplayer_notif_cover_$key.jpg'));
      await file.writeAsBytes(bytes, flush: true);
      return Uri.file(file.path);
    } catch (_) {
      return null;
    }
  }

  Future<Uri?> _artUriFor(TrackToPlayModel track) async {
    if (track.coverBytes != null && track.coverBytes!.isNotEmpty) {
      return _writeTempCover(track.path.hashCode, track.coverBytes!);
    }
    final url = track.coverUrl;
    if (url == null || url.isEmpty) return null;

    try {
      final headers = YandexDiskAPI.shared.previewHeaders ?? const {};
      final response = await http.get(Uri.parse(url), headers: headers);
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          response.bodyBytes.isNotEmpty) {
        return _writeTempCover(track.path.hashCode, response.bodyBytes);
      }
    } catch (_) {}
    return null;
  }

  Future<MediaItem> _mediaItemFor(TrackToPlayModel track, int index) async {
    return MediaItem(
      id: '${index}_${track.path}',
      title: track.title,
      album: track.programLabel?.isNotEmpty == true
          ? track.programLabel!
          : 'FitPlayer',
      artUri: await _artUriFor(track),
    );
  }

  /// Очередь через ConcatenatingAudioSource — нужен для next/prev на lock screen.
  Future<void> _playPlaylist(int startIndex) async {
    if (_playlist.isEmpty) return;
    try {
      final sources = <AudioSource>[];
      for (var i = 0; i < _playlist.length; i++) {
        final track = _playlist[i];
        final tag = await _mediaItemFor(track, i);
        if (track.isLocal) {
          sources.add(AudioSource.file(track.path, tag: tag));
        } else {
          final url = await YandexDiskAPI.shared.getDirectVideoUrl(
            path: track.path,
          );
          sources.add(AudioSource.uri(url, tag: tag));
        }
      }
      final playlistSrc = ConcatenatingAudioSource(children: sources);
      final start = startIndex.clamp(0, sources.length - 1);

      await _player.setAudioSource(
        playlistSrc,
        initialIndex: start,
        initialPosition: Duration.zero,
      );
      await _player.setLoopMode(state.loopMode);
      await _player.setShuffleModeEnabled(state.isShuffle);
      if (state.isShuffle) {
        await _player.shuffle();
      }

      final track = _playlist[start];
      _lastUiIndex = start;
      _fadingOutTail = false;
      _cancelFade();
      await _setVolume(1);
      state = state.copyWith(
        trackTitle: track.title,
        programLabel: track.programLabel,
        coverUrl: track.coverUrl,
        coverBytes: track.coverBytes,
        position: Duration.zero,
        isTrackView: true,
        isLoad: false,
        isInterTrackDelay: false,
        interTrackRemaining: Duration.zero,
        interTrackTotal: Duration.zero,
      );
      await _player.play();
    } catch (e) {
      state = state.copyWith(
        isLoad: false,
        isTrackView: false,
        isInterTrackDelay: false,
      );
      rethrow;
    }
  }

  Future<void> _beginInterTrackDelay(Duration total) async {
    if (_startingGap) return;
    _startingGap = true;
    try {
      await _player.pause();
      _cancelFade();
      _fadingOutTail = false;
      await _setVolume(0);
      final idx = (_player.currentIndex ?? 0).clamp(0, _playlist.length - 1);
      final upcoming = _playlist[idx];
      state = state.copyWith(
        isInterTrackDelay: true,
        interTrackRemaining: total,
        interTrackTotal: total,
        isPlaying: false,
        trackTitle: upcoming.title,
        programLabel: upcoming.programLabel,
        coverUrl: upcoming.coverUrl,
        coverBytes: upcoming.coverBytes,
        position: Duration.zero,
      );

      _gapTicker?.cancel();
      final started = DateTime.now();
      _gapTicker = Timer.periodic(const Duration(milliseconds: 200), (t) {
        final left = total - DateTime.now().difference(started);
        if (left <= Duration.zero) {
          t.cancel();
          skipInterTrackDelay();
        } else {
          state = state.copyWith(interTrackRemaining: left);
        }
      });
    } finally {
      _startingGap = false;
    }
  }

  Future<void> _cancelGap() async {
    _gapTicker?.cancel();
    _gapTicker = null;
    if (state.isInterTrackDelay) {
      state = state.copyWith(
        isInterTrackDelay: false,
        interTrackRemaining: Duration.zero,
        interTrackTotal: Duration.zero,
      );
    }
  }

  /// Досрочный пропуск паузы — трек уже выбран плеером, play + fade-in.
  Future<void> skipInterTrackDelay() async {
    await _cancelGap();
    await _fadeIn();
    await _player.play();
  }

  Future<void> toggleShuffle() async {
    final enabled = !state.isShuffle;
    await _player.setShuffleModeEnabled(enabled);
    if (enabled) {
      await _player.shuffle();
    }
    state = state.copyWith(isShuffle: enabled);
  }

  /// off → all → one → off
  Future<void> cycleLoopMode() async {
    final next = switch (state.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await _player.setLoopMode(next);
    state = state.copyWith(loopMode: next);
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
    String? coverUrl;
    Uint8List? coverBytes;
    try {
      final embedded =
          await CoverArtCache.instance.tryEmbeddedLocal(loc.path);
      coverBytes = embedded?.bytes;
      if (coverBytes == null) {
        final base = await ref.read(localFilesProvider.notifier).getBasePath();
        final relative = p.relative(loc.path, from: base);
        if (!relative.startsWith('..')) {
          final yandexPath =
              'disk:/$baseFolderYandex/${relative.replaceAll('\\', '/')}';
          final art = await CoverArtCache.instance.coverFast(
            resourcePath: yandexPath,
            fileName: loc.name,
            isDirectory: loc.isDerictory,
          );
          coverUrl = art?.networkUrl;
        }
      }
    } catch (_) {}
    return TrackToPlayModel(
      title: loc.name,
      path: loc.path,
      isLocal: true,
      programLabel: ProgramLabelService.fromPath(loc.path),
      coverUrl: coverUrl,
      coverBytes: coverBytes,
    );
  }

  Future<TrackToPlayModel> _getTrackYandex(DiskResource r) async {
    LocalFileInfo? loc = await ref
        .read(localFilesProvider.notifier)
        .getLocalFileInfoIfExists(r.path, r.type == "dir");
    Uint8List? coverBytes;
    if (loc != null) {
      final embedded =
          await CoverArtCache.instance.tryEmbeddedLocal(loc.path);
      coverBytes = embedded?.bytes;
    }
    final art = await CoverArtCache.instance.coverFast(
      resourcePath: r.path,
      fileName: r.name,
      isDirectory: r.type == 'dir',
    );
    final pathForLabel = loc?.path ?? r.path;
    return TrackToPlayModel(
      title: loc?.name ?? r.name,
      path: pathForLabel,
      isLocal: loc != null,
      programLabel: ProgramLabelService.fromPath(pathForLabel),
      coverUrl: coverBytes == null ? art?.networkUrl : null,
      coverBytes: coverBytes,
    );
  }

  void expand() {
    if (state.isTrackView) {
      state = state.copyWith(isExpanded: true);
    }
  }

  void collapse() {
    state = state.copyWith(isExpanded: false);
  }

  void toggleExpanded() {
    if (!state.isTrackView) return;
    state = state.copyWith(isExpanded: !state.isExpanded);
  }

  Future<void> playNext() async {
    if (state.isInterTrackDelay) {
      await skipInterTrackDelay();
      return;
    }
    if (_player.hasNext) {
      _fadingOutTail = false;
      await _player.seekToNext();
      // fade-in сработает через currentIndexStream
    }
  }

  Future<void> playPrevious() async {
    if (state.isInterTrackDelay) {
      await _cancelGap();
    }
    _fadingOutTail = false;
    if (_player.position > const Duration(seconds: 3)) {
      await _setVolume(1);
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }
    if (_player.hasPrevious) {
      await _player.seekToPrevious();
      await _player.play();
      // fade-in через currentIndexStream
    } else {
      await _setVolume(1);
      await _player.seek(Duration.zero);
      await _player.play();
    }
  }

  Future<void> stop() async {
    await _cancelGap();
    _cancelFade();
    _fadingOutTail = false;
    _lastUiIndex = null;
    await _setVolume(1);
    await _player.stop();
    _playlist = [];
    state = state.copyWith(
      isTrackView: false,
      isExpanded: false,
      isInterTrackDelay: false,
      interTrackRemaining: Duration.zero,
      interTrackTotal: Duration.zero,
      trackTitle: '',
      programLabel: null,
      coverUrl: null,
      coverBytes: null,
      position: Duration.zero,
      isPlaying: false,
    );
  }

  Future<void> pause() async {
    if (state.isInterTrackDelay) return;
    await _player.pause();
  }

  Future<void> resume() async {
    if (state.isInterTrackDelay) {
      await skipInterTrackDelay();
      return;
    }
    await _player.play();
  }

  Future<void> seek(Duration position) async {
    if (state.isInterTrackDelay) return;
    _fadingOutTail = false;
    _cancelFade();
    await _setVolume(1);
    await _player.seek(position);
  }

  @override
  void dispose() {
    _gapTicker?.cancel();
    _cancelFade();
    _playerStateSub?.cancel();
    _durationSub?.cancel();
    _positionSub?.cancel();
    _currentIndexSub?.cancel();
    _discontinuitySub?.cancel();
    _player.dispose();
    super.dispose();
  }
}

class AudioPlayerState {
  final String trackTitle;
  final String? programLabel;
  final String? coverUrl;
  final Uint8List? coverBytes;
  final Duration duration;
  final Duration position;
  final bool isPlaying;
  final bool isTrackView;
  final bool isLoad;
  final bool isExpanded;
  final bool isShuffle;
  final LoopMode loopMode;
  final bool isInterTrackDelay;
  final Duration interTrackRemaining;
  final Duration interTrackTotal;

  AudioPlayerState({
    this.isLoad = false,
    this.trackTitle = '',
    this.programLabel,
    this.coverUrl,
    this.coverBytes,
    this.duration = Duration.zero,
    this.position = Duration.zero,
    this.isPlaying = false,
    this.isTrackView = false,
    this.isExpanded = false,
    this.isShuffle = false,
    this.loopMode = LoopMode.all,
    this.isInterTrackDelay = false,
    this.interTrackRemaining = Duration.zero,
    this.interTrackTotal = Duration.zero,
  });

  double get interTrackProgress {
    if (interTrackTotal.inMilliseconds <= 0) return 0;
    final left = interTrackRemaining.inMilliseconds
        .clamp(0, interTrackTotal.inMilliseconds);
    return left / interTrackTotal.inMilliseconds;
  }

  static const Object _unset = Object();

  AudioPlayerState copyWith({
    bool? isLoad,
    String? trackTitle,
    Object? programLabel = _unset,
    Object? coverUrl = _unset,
    Object? coverBytes = _unset,
    Duration? duration,
    Duration? position,
    bool? isPlaying,
    bool? isTrackView,
    bool? isExpanded,
    bool? isShuffle,
    LoopMode? loopMode,
    bool? isInterTrackDelay,
    Duration? interTrackRemaining,
    Duration? interTrackTotal,
  }) {
    return AudioPlayerState(
      isLoad: isLoad ?? this.isLoad,
      trackTitle: trackTitle ?? this.trackTitle,
      programLabel: identical(programLabel, _unset)
          ? this.programLabel
          : programLabel as String?,
      coverUrl: identical(coverUrl, _unset) ? this.coverUrl : coverUrl as String?,
      coverBytes:
          identical(coverBytes, _unset)
              ? this.coverBytes
              : coverBytes as Uint8List?,
      duration: duration ?? this.duration,
      position: position ?? this.position,
      isPlaying: isPlaying ?? this.isPlaying,
      isTrackView: isTrackView ?? this.isTrackView,
      isExpanded: isExpanded ?? this.isExpanded,
      isShuffle: isShuffle ?? this.isShuffle,
      loopMode: loopMode ?? this.loopMode,
      isInterTrackDelay: isInterTrackDelay ?? this.isInterTrackDelay,
      interTrackRemaining: interTrackRemaining ?? this.interTrackRemaining,
      interTrackTotal: interTrackTotal ?? this.interTrackTotal,
    );
  }
}

class TrackToPlayModel {
  final String title;
  final String path;
  final bool isLocal;
  final String? programLabel;
  final String? coverUrl;
  final Uint8List? coverBytes;
  TrackToPlayModel({
    required this.title,
    required this.path,
    required this.isLocal,
    this.programLabel,
    this.coverUrl,
    this.coverBytes,
  });
}
