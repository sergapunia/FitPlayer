import 'dart:convert';
import 'dart:developer';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/downloads_state.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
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
  PlaylistNotifier({required this.ref})
    : super(
        PlaylistsState(isLoad: false, playlists: [], localFilesForPlay: {}),
      ) {
    init();
  }
  Future<void> init() async {
    List<PlaylistModel> plays = _getPlaylistsFromShared();
    await _getFilesForPlaylists(plays);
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
    List<PlaylistModel> plays =
        state.playlists.where((e) => e.id != id).toList();
    state = state.copyWith(playlists: plays);
    await _setPlaylistsToShared(plays);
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
