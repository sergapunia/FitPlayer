import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';

typedef LocalTrackLookup = Future<LocalFileInfo?> Function(
  String name,
  String path,
);

/// Резолв локальных файлов для треков плейлистов.
class PlaylistLocalFilesResolver {
  const PlaylistLocalFilesResolver();

  Future<Map<String, List<LocalFileInfo>>> resolveAll({
    required List<PlaylistModel> plays,
    required LocalTrackLookup lookup,
  }) async {
    final localFiles = <String, List<LocalFileInfo>>{};
    final futures = <Future>[];
    for (final play in plays) {
      futures.add(_resolvePlaylist(play, lookup, localFiles));
    }
    await Future.wait(futures);
    return localFiles;
  }

  Future<void> _resolvePlaylist(
    PlaylistModel play,
    LocalTrackLookup lookup,
    Map<String, List<LocalFileInfo>> localFiles,
  ) async {
    final futures = <Future>[];
    for (final track in play.tracks) {
      futures.add(_resolveTrack(play.id, track, lookup, localFiles));
    }
    await Future.wait(futures);
  }

  Future<void> _resolveTrack(
    String playlistId,
    TrackInPlaylist track,
    LocalTrackLookup lookup,
    Map<String, List<LocalFileInfo>> localFiles,
  ) async {
    final data = await lookup(track.name, track.path);
    if (data != null) {
      final old = [...(localFiles[playlistId] ?? <LocalFileInfo>[])];
      old.add(data);
      localFiles[playlistId] = old;
    }
  }
}
