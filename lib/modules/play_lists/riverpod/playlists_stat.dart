import 'dart:convert';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/downloads_state.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/public_playlist_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:uuid/uuid.dart';

final playlistProvider =
    StateNotifierProvider<PlaylistNotifier, PlaylistsState>(
      (ref) => PlaylistNotifier(ref: ref),
    );

class PlaylistNotifier extends StateNotifier<PlaylistsState> {
  Ref ref;
  Map<String, List<LocalFileInfo>> localFiles = {};
  final String keyShared = "playlists";
  final PublicPlaylistRepo _publicRepo = PublicPlaylistRepo();

  PlaylistNotifier({required this.ref})
    : super(
        PlaylistsState(isLoad: false, playlists: [], localFilesForPlay: {}),
      ) {
    init();
  }

  Future<void> init() async {
    List<PlaylistModel> plays = _getPlaylistsFromShared();
    await _getFilesForPlaylists(plays);
    await _syncPublicMeta(plays);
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
      await _setPlaylistsToShared(updated);
    }
  }

  Future<void> _getFilesForPlaylists(List<PlaylistModel> plays) async {
    state = state.copyWith(isLoad: true);
    localFiles = {};
    List<Future> futures = [];
    for (PlaylistModel p in plays) {
      futures.add(_getFilesForOnlyPlay(p));
    }
    await Future.wait(futures);
    state = state.copyWith(
      playlists: plays,
      localFilesForPlay: localFiles,
      isLoad: false,
    );
  }

  Future<void> _getFilesForOnlyPlay(PlaylistModel play) async {
    List<Future> futures = [];
    for (TrackInPlaylist i in play.tracks) {
      futures.add(_getLocalTrack(play.id, i));
    }
    await Future.wait(futures);
  }

  Future<void> _getLocalTrack(String idPlayer, TrackInPlaylist track) async {
    LocalFileInfo? data = await ref
        .read(localFilesProvider.notifier)
        .getFileWithNameAndPath(track.name, track.path);
    if (data != null) {
      List<LocalFileInfo> old = [...(localFiles[idPlayer] ?? [])];
      old.add(data);
      localFiles[idPlayer] = old;
    }
  }

  List<PlaylistModel> _getPlaylistsFromShared() {
    List<String> data = (SharedService.pref.getStringList(keyShared)) ?? [];
    return data
        .map(
          (e) =>
              PlaylistModel.fromMap(Map<String, dynamic>.from(jsonDecode(e))),
        )
        .toList();
  }

  Future<void> _setPlaylistsToShared(List<PlaylistModel> plays) async {
    await SharedService.pref.setStringList(
      keyShared,
      plays.map((e) => jsonEncode(e.toMap())).toList(),
    );
  }

  Future<void> addNewPlaylist(String name) async {
    List<PlaylistModel> old = [...state.playlists];
    var uuid = Uuid();
    String id = uuid.v4();
    old.add(PlaylistModel(id: id, name: name, tracks: []));
    state = state.copyWith(playlists: old);
    await _setPlaylistsToShared(old);
  }

  Future<void> removePlaylist(String id) async {
    final target = _getPlaylistWithId(id);
    if (target?.isPublic == true) {
      try {
        await _publicRepo.unpublish(id);
      } catch (e) {
        log('unpublish on delete: $e');
      }
    }
    List<PlaylistModel> plays =
        state.playlists.where((e) => e.id != id).toList();
    state = state.copyWith(playlists: plays);
    await _setPlaylistsToShared(plays);
  }

  Future<void> setPlaylistPublic(String id, bool makePublic) async {
    final uid = ref.read(uidUserFirebase);
    if (uid == null) return;
    final play = _getPlaylistWithId(id);
    if (play == null) return;

    if (makePublic && play.tracks.isEmpty) {
      throw StateError('Добавьте хотя бы один трек перед публикацией');
    }

    final ownerName = ref.read(userDataProvider)?.email ?? uid;
    final updated = play.copyWith(
      isPublic: makePublic,
      ownerId: uid,
      ownerName: ownerName,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    if (makePublic) {
      await _publicRepo.publish(
        updated,
        ownerId: uid,
        ownerName: ownerName,
      );
    } else {
      await _publicRepo.unpublish(id);
    }

    await _replacePlaylist(updated);
  }

  Future<void> _replacePlaylist(PlaylistModel updated) async {
    final old = [...state.playlists];
    final i = old.indexWhere((e) => e.id == updated.id);
    if (i < 0) return;
    old[i] = updated;
    state = state.copyWith(playlists: old);
    await _setPlaylistsToShared(old);
  }

  Future<void> _syncIfPublic(PlaylistModel play) async {
    if (!play.isPublic) return;
    final uid = ref.read(uidUserFirebase);
    if (uid == null) return;
    final ownerName = ref.read(userDataProvider)?.email ?? uid;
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

  bool _chekValidTrackToPlaylistAdd(String idPlaylist, TrackInPlaylist track) {
    PlaylistModel? play = _getPlaylistWithId(idPlaylist);
    if (play == null) {
      return false;
    } else if (play.tracks.isEmpty) {
      return true;
    } else if (play.tracks.first.getProgrammName() == track.getProgrammName()) {
      return true;
    } else {
      return false;
    }
  }

  List<PlaylistModel> getPlaylistsValidateForTrack(TrackInPlaylist track) {
    return state.playlists.where((e) {
      return _chekValidTrackToPlaylistAdd(e.id, track);
    }).toList();
  }

  PlaylistModel? _getPlaylistWithId(String id) {
    List<PlaylistModel> data =
        state.playlists.where((e) => e.id == id).toList();
    if (data.isNotEmpty) {
      return data.first;
    }
    return null;
  }

  Future<void> downloadTrackAndAddMultyPlaylists(
    BuildContext context,
    List<String> selectedIds,
    DiskResource resourse,
  ) async {
    await ref
        .read(downloadProvider.notifier)
        .startDownloadYandex(context, resourse);
    await addTrackToMultyPlaylists(
      selectedIds,
      TrackInPlaylist(
        name: resourse.name,
        path: PathService.extractRelativeFolderPath(resourse.path),
      ),
    );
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
    if (_chekValidTrackToPlaylistAdd(id, track)) {
      List<PlaylistModel> old = [...state.playlists];
      for (int i = 0; i < old.length; i += 1) {
        if (old[i].id == id) {
          old[i] = old[i].copyWith(tracks: [...old[i].tracks, track]);
          break;
        }
      }
      state = state.copyWith(playlists: old);
      await _setPlaylistsToShared(old);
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
        old[i] = old[i].copyWith(tracks: updatedTracks);
        break;
      }
    }
    state = state.copyWith(playlists: old);
    await _setPlaylistsToShared(old);
    final updated = old.firstWhere((e) => e.id == id);
    await _syncIfPublic(updated);
  }

  /// Копия публичного плейлиста в локальные «Мои».
  Future<PlaylistModel> importPublicPlaylist(PlaylistModel public) async {
    final uuid = const Uuid();
    final local = PlaylistModel(
      id: uuid.v4(),
      name: public.name,
      tracks: List.from(public.tracks),
      isPublic: false,
      likesCount: 0,
      ownerId: ref.read(uidUserFirebase),
      ownerName: ref.read(userDataProvider)?.email,
    );
    final old = [...state.playlists, local];
    state = state.copyWith(playlists: old);
    await _setPlaylistsToShared(old);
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
