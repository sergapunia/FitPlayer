import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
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
  List<int> _order = [];
  int _currentIndex = 0;
  int? _pendingIndex;
  Timer? _gapTicker;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<ProcessingState>? _processingSub;
  bool _handlingComplete = false;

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
      }
    });

    _processingSub = _player.processingStateStream.listen((ps) {
      if (ps == ProcessingState.completed) {
        _onTrackCompleted();
      }
    });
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
    await _cancelGap(clearPending: true);
    _playlist = await _generateTracksFromYandex(audioOnly);
    _rebuildOrder(preferFirst: start);
    await _playIndex(start);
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
    await _cancelGap(clearPending: true);
    _playlist = await _generateTracksFromLocal(audioOnly);
    _rebuildOrder(preferFirst: start);
    await _playIndex(start);
  }

  void _rebuildOrder({int? preferFirst}) {
    _order = List.generate(_playlist.length, (i) => i);
    if (state.isShuffle && _order.length > 1) {
      _order.shuffle(math.Random());
      if (preferFirst != null) {
        _order.remove(preferFirst);
        _order.insert(0, preferFirst);
      }
    }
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

  Future<void> _playIndex(int index) async {
    if (_playlist.isEmpty) return;
    final i = index.clamp(0, _playlist.length - 1);
    _currentIndex = i;
    _pendingIndex = null;
    final track = _playlist[i];
    try {
      final tag = await _mediaItemFor(track, i);
      final AudioSource source;
      if (track.isLocal) {
        source = AudioSource.file(track.path, tag: tag);
      } else {
        final url = await YandexDiskAPI.shared.getDirectVideoUrl(
          path: track.path,
        );
        source = AudioSource.uri(url, tag: tag);
      }
      await _player.setAudioSource(source);
      // LoopMode.one обрабатываем сами в _onTrackCompleted.
      await _player.setLoopMode(LoopMode.off);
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

  int? _nextIndex() {
    if (_playlist.isEmpty || _order.isEmpty) return null;
    final pos = _order.indexOf(_currentIndex);
    if (pos < 0) return null;
    if (pos + 1 < _order.length) return _order[pos + 1];
    if (state.loopMode == LoopMode.all) return _order.first;
    return null;
  }

  int? _previousIndex() {
    if (_playlist.isEmpty || _order.isEmpty) return null;
    final pos = _order.indexOf(_currentIndex);
    if (pos < 0) return null;
    if (pos - 1 >= 0) return _order[pos - 1];
    if (state.loopMode == LoopMode.all) return _order.last;
    return null;
  }

  Future<void> _onTrackCompleted() async {
    if (_handlingComplete || state.isInterTrackDelay) return;
    _handlingComplete = true;
    try {
      if (state.loopMode == LoopMode.one) {
        await _player.seek(Duration.zero);
        await _player.play();
        return;
      }
      final next = _nextIndex();
      if (next == null) {
        state = state.copyWith(isPlaying: false);
        return;
      }
      final delay = ref.read(trackDelayProvider);
      if (delay <= Duration.zero) {
        await _playIndex(next);
      } else {
        await _beginInterTrackDelay(next, delay);
      }
    } finally {
      _handlingComplete = false;
    }
  }

  Future<void> _beginInterTrackDelay(int nextIndex, Duration total) async {
    await _player.pause();
    _pendingIndex = nextIndex;
    final upcoming = _playlist[nextIndex];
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
  }

  Future<void> _cancelGap({bool clearPending = false}) async {
    _gapTicker?.cancel();
    _gapTicker = null;
    if (clearPending) _pendingIndex = null;
    if (state.isInterTrackDelay) {
      state = state.copyWith(
        isInterTrackDelay: false,
        interTrackRemaining: Duration.zero,
        interTrackTotal: Duration.zero,
      );
    }
  }

  /// Досрочный пропуск паузы между треками.
  Future<void> skipInterTrackDelay() async {
    final next = _pendingIndex;
    await _cancelGap(clearPending: true);
    if (next == null) return;
    await _playIndex(next);
  }

  Future<void> toggleShuffle() async {
    final enabled = !state.isShuffle;
    state = state.copyWith(isShuffle: enabled);
    _rebuildOrder(preferFirst: _currentIndex);
  }

  /// off → all → one → off
  Future<void> cycleLoopMode() async {
    final next = switch (state.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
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
    final next = _nextIndex();
    if (next == null) return;
    await _playIndex(next);
  }

  Future<void> playPrevious() async {
    if (state.isInterTrackDelay) {
      await _cancelGap(clearPending: true);
    }
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
      return;
    }
    final prev = _previousIndex();
    if (prev == null) {
      await _player.seek(Duration.zero);
      return;
    }
    await _playIndex(prev);
  }

  Future<void> stop() async {
    await _cancelGap(clearPending: true);
    await _player.stop();
    _playlist = [];
    _order = [];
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
    await _player.seek(position);
  }

  @override
  void dispose() {
    _gapTicker?.cancel();
    _playerStateSub?.cancel();
    _durationSub?.cancel();
    _positionSub?.cancel();
    _processingSub?.cancel();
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
