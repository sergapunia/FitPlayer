import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/playlist_local_repository.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/public_playlist_repo.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_local_files_resolver.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_track_validation_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:uuid/uuid.dart';

final playlistProvider =
    StateNotifierProvider<PlaylistNotifier, PlaylistsState>(
      (ref) => PlaylistNotifier(ref: ref),
    );

class PlaylistNotifier extends StateNotifier<PlaylistsState> {
  Ref ref;
  Map<String, List<LocalFileInfo>> localFiles = {};
  final PublicPlaylistRepo _publicRepo = PublicPlaylistRepo();
  final PlaylistLocalRepository _localRepo = PlaylistLocalRepository();
  final PlaylistTrackValidationService _validation =
      const PlaylistTrackValidationService();
  final PlaylistLocalFilesResolver _filesResolver =
      const PlaylistLocalFilesResolver();

  PlaylistNotifier({required this.ref})
    : super(
        PlaylistsState(isLoad: false, playlists: [], localFilesForPlay: {}),
      ) {
    init();
  }

  Future<void> init() async {
    List<PlaylistModel> plays = _sortedByNewest(_localRepo.loadPlaylists());
    await _getFilesForPlaylists(plays);
    await _syncPublicMeta(plays);
  }

  List<PlaylistModel> _sortedByNewest(List<PlaylistModel> plays) {
    final copy = [...plays];
    copy.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return copy;
  }

  /// Подтягивает likesCount с Firebase для публичных плейлистов пользователя.
  Future<void> _syncPublicMeta(List<PlaylistModel> plays) async {
    final publicOnes = plays.where((p) => p.isPublic).toList();
    if (publicOnes.isEmpty) return;
    var updated = [...plays];
    var changed = false;
    for (final p in publicOnes) {
      try {
        final remote = await _publicRepo.getRemoteLikesCount(p.id);
        if (remote != null && remote != p.likesCount) {
          final i = updated.indexWhere((e) => e.id == p.id);
          if (i >= 0) {
            updated[i] = updated[i].copyWith(likesCount: remote);
            changed = true;
          }
        }
      } catch (e) {
        log('sync likes for ${p.id}: $e');
      }
    }
    if (changed) {
      state = state.copyWith(playlists: updated);
      await _localRepo.savePlaylists(updated);
    }
  }

  Future<void> _getFilesForPlaylists(List<PlaylistModel> plays) async {
    // Не прячем уже загруженный список за лоадером при повторном init.
    final showLoader = state.playlists.isEmpty;
    if (showLoader) {
      state = state.copyWith(isLoad: true);
    }
    localFiles = await _filesResolver.resolveAll(
      plays: plays,
      lookup: (name, path) =>
          ref.read(localFilesProvider.notifier).getFileWithNameAndPath(name, path),
    );
    state = state.copyWith(
      playlists: plays,
      localFilesForPlay: localFiles,
      isLoad: false,
    );
  }

  Future<String> addNewPlaylist(String name) async {
    List<PlaylistModel> old = [...state.playlists];
    var uuid = Uuid();
    String id = uuid.v4();
    old.insert(
      0,
      PlaylistModel(
        id: id,
        name: name,
        tracks: [],
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    state = state.copyWith(playlists: old);
    await _localRepo.savePlaylists(old);
    return id;
  }

  Future<void> removePlaylist(String id) async {
    final target = _getPlaylistWithId(id);
    if (target?.isPublic == true) {
      try {
        await _publicRepo.unpublish(id);
        ref.read(publicPlaylistsProvider.notifier).removeFromList(id);
      } catch (e) {
        log('unpublish on delete: $e');
      }
    }
    List<PlaylistModel> plays =
        state.playlists.where((e) => e.id != id).toList();
    state = state.copyWith(playlists: plays);
    await _localRepo.savePlaylists(plays);
  }

  Future<void> setPlaylistPublic(String id, bool makePublic) async {
    final uid = ref.read(uidUserFirebase);
    if (uid == null) return;
    final play = _getPlaylistWithId(id);
    if (play == null) return;

    if (makePublic && play.tracks.isEmpty) {
      throw StateError('Добавьте хотя бы один трек перед публикацией');
    }

    final ownerName = _publicOwnerName(uid);

    if (makePublic) {
      final forPublish = play.copyWith(
        isPublic: true,
        ownerId: uid,
        ownerName: ownerName,
        likesCount: 0,
        likedByMe: false,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await _publicRepo.publish(
        forPublish,
        ownerId: uid,
        ownerName: ownerName,
      );
      final remoteLikes = await _publicRepo.getRemoteLikesCount(id) ?? 0;
      await _replacePlaylist(forPublish.copyWith(likesCount: remoteLikes));
      // ignore: unawaited_futures
      ref.read(publicPlaylistsProvider.notifier).refresh();
    } else {
      await _publicRepo.unpublish(id);
      ref.read(publicPlaylistsProvider.notifier).removeFromList(id);
      await _replacePlaylist(
        play.copyWith(
          isPublic: false,
          likesCount: 0,
          likedByMe: false,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  Future<void> _replacePlaylist(PlaylistModel updated) async {
    final old = [...state.playlists];
    final i = old.indexWhere((e) => e.id == updated.id);
    if (i < 0) return;
    old[i] = updated;
    final sorted = _sortedByNewest(old);
    state = state.copyWith(playlists: sorted);
    await _localRepo.savePlaylists(sorted);
  }

  Future<void> _syncIfPublic(PlaylistModel play) async {
    if (!play.isPublic) return;
    final uid = ref.read(uidUserFirebase);
    if (uid == null) return;
    final ownerName = _publicOwnerName(uid);
    try {
      await _publicRepo.publish(
        play,
        ownerId: uid,
        ownerName: ownerName,
      );
    } catch (e) {
      log('sync public playlist: $e');
    }
  }

  String _publicOwnerName(String uid) {
    final user = ref.read(userDataProvider);
    if (user != null && user.hasTelegramNick) {
      return user.telegramNick!;
    }
    return uid;
  }

  /// Обновляет отображаемое имя автора в локальных публичных плейлистах.
  Future<void> applyOwnerDisplayName(String ownerName) async {
    final uid = ref.read(uidUserFirebase);
    if (uid == null) return;
    var changed = false;
    final next = state.playlists.map((p) {
      if (p.ownerId == uid && p.ownerName != ownerName) {
        changed = true;
        return p.copyWith(ownerName: ownerName);
      }
      return p;
    }).toList();
    if (!changed) return;
    state = state.copyWith(playlists: next);
    await _localRepo.savePlaylists(next);
  }

  List<PlaylistModel> getPlaylistsValidateForTrack(TrackInPlaylist track) {
    return _validation.filterValidPlaylists(state.playlists, track);
  }

  List<String> playlistIdsContainingTrack(TrackInPlaylist track) {
    return state.playlists
        .where((p) => p.tracks.contains(track))
        .map((p) => p.id)
        .toList();
  }

  PlaylistModel? _getPlaylistWithId(String id) {
    List<PlaylistModel> data =
        state.playlists.where((e) => e.id == id).toList();
    if (data.isNotEmpty) {
      return data.first;
    }
    return null;
  }

  /// После скачивания (download — в presentation) добавляет трек в плейлисты.
  Future<void> addDownloadedTrackToPlaylists(
    List<String> selectedIds,
    DiskResource resourse,
  ) async {
    await addTrackToMultyPlaylists(
      selectedIds,
      TrackInPlaylist(
        name: resourse.name,
        path: PathService.extractRelativeFolderPath(resourse.path),
      ),
    );
    await init();
  }

  /// Синхронизирует членство уже скачанного трека по отмеченным плейлистам.
  Future<void> syncTrackInPlaylists(
    TrackInPlaylist track,
    List<String> selectedIds,
  ) async {
    final valid = getPlaylistsValidateForTrack(track);
    final currentlyIn = valid
        .where((p) => p.tracks.contains(track))
        .map((p) => p.id)
        .toSet();
    final selected = selectedIds.toSet();

    final futures = <Future>[];
    for (final id in selected.difference(currentlyIn)) {
      futures.add(addTrackToPlaylist(id, track));
    }
    for (final id in currentlyIn.difference(selected)) {
      futures.add(removeTrackFromPlaylist(id, track));
    }
    await Future.wait(futures);
    await init();
  }

  Future<void> addTrackToMultyPlaylists(
    List<String> ids,
    TrackInPlaylist track,
  ) async {
    if (ids.isEmpty) {
      return;
    }
    List<Future> futures = [];
    for (String i in ids) {
      futures.add(addTrackToPlaylist(i, track));
    }
    await Future.wait(futures);
  }

  Future<void> addTrackToPlaylist(String id, TrackInPlaylist track) async {
    final play = _getPlaylistWithId(id);
    if (play == null || play.tracks.contains(track)) return;
    if (_validation.canAddTrack(play, track)) {
      List<PlaylistModel> old = [...state.playlists];
      for (int i = 0; i < old.length; i += 1) {
        if (old[i].id == id) {
          old[i] = old[i].copyWith(
            tracks: [...old[i].tracks, track],
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          );
          break;
        }
      }
      old = _sortedByNewest(old);
      state = state.copyWith(playlists: old);
      await _localRepo.savePlaylists(old);
      final updated = old.firstWhere((e) => e.id == id);
      await _syncIfPublic(updated);
    }
  }

  Future<void> removeTrackFromPlaylist(String id, TrackInPlaylist track) async {
    List<PlaylistModel> old = [...state.playlists];
    for (int i = 0; i < old.length; i++) {
      if (old[i].id == id) {
        List<TrackInPlaylist> updatedTracks = List.from(old[i].tracks)
          ..removeWhere((t) => t.name == track.name && t.path == track.path);
        old[i] = old[i].copyWith(
          tracks: updatedTracks,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        );
        break;
      }
    }
    old = _sortedByNewest(old);
    state = state.copyWith(playlists: old);
    await _localRepo.savePlaylists(old);
    final updated = old.firstWhere((e) => e.id == id);
    await _syncIfPublic(updated);
  }

  /// Копия публичного плейлиста в локальные «Мои».
  Future<PlaylistModel> importPublicPlaylist(PlaylistModel public) async {
    final already = state.playlists.cast<PlaylistModel?>().firstWhere(
          (p) =>
              p?.sourcePublicId == public.id ||
              p?.id == public.id,
          orElse: () => null,
        );
    if (already != null) return already;

    final uuid = const Uuid();
    final uid = ref.read(uidUserFirebase);
    final local = PlaylistModel(
      id: uuid.v4(),
      name: public.name,
      tracks: List.from(public.tracks),
      isPublic: false,
      likesCount: 0,
      ownerId: uid,
      ownerName: uid == null ? null : _publicOwnerName(uid),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      sourcePublicId: public.id,
    );
    final old = _sortedByNewest([local, ...state.playlists]);
    state = state.copyWith(playlists: old);
    await _localRepo.savePlaylists(old);
    await _getFilesForPlaylists(old);
    return local;
  }
}

class PlaylistsState {
  final bool isLoad;
  final Map<String, List<LocalFileInfo>> localFilesForPlay;
  final List<PlaylistModel> playlists;
  PlaylistsState({
    required this.isLoad,
    required this.playlists,
    required this.localFilesForPlay,
  });
  PlaylistsState copyWith({
    bool? isLoad,
    List<PlaylistModel>? playlists,
    Map<String, List<LocalFileInfo>>? localFilesForPlay,
  }) {
    return PlaylistsState(
      localFilesForPlay: localFilesForPlay ?? this.localFilesForPlay,
      isLoad: isLoad ?? this.isLoad,
      playlists: playlists ?? this.playlists,
    );
  }
}
