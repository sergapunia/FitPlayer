import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';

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
    // Порядок = порядок tracks в плейлисте (не параллельный Future.wait).
    final ordered = <LocalFileInfo>[];
    for (final track in play.tracks) {
      final data = await lookup(track.name, track.path);
      if (data != null) ordered.add(data);
    }
    localFiles[play.id] = ordered;
  }
}
