import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/program_label_service.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_program_cover.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_yandex_path.dart';

/// Обложка плейлиста = обложка папки программы, как у каталога.
class PlaylistProgramCoverService {
  const PlaylistProgramCoverService();

  PlaylistProgramCover? resolve(PlaylistModel play) {
    if (play.tracks.isEmpty) return null;
    return resolveTrack(play.tracks.first);
  }

  PlaylistProgramCover? resolveTrack(TrackInPlaylist track) {
    final diskPath = PlaylistYandexPath.toDiskPath(track);
    final programName = ProgramLabelService.fromPath(diskPath) ??
        _fallbackProgramName(track);
    if (programName == null || programName.isEmpty) return null;

    final folder = _programFolderPath(diskPath, programName);
    if (folder == null || folder.isEmpty) return null;
    return PlaylistProgramCover(
      programName: programName,
      folderDiskPath: folder,
    );
  }

  String? _fallbackProgramName(TrackInPlaylist track) {
    final first = track.getProgrammName();
    if (first.isEmpty) return null;
    return first;
  }

  String? _programFolderPath(String fileDiskPath, String programName) {
    var folder = CoverArtCache.instance.folderPathOf(fileDiskPath);
    while (folder.isNotEmpty && folder != 'disk:' && folder != 'disk:/') {
      final name = _leafName(folder);
      if (name == programName || name.trim() == programName.trim()) {
        return folder;
      }
      if (folder == 'disk:/$baseFolderYandex') break;
      final parent = CoverArtCache.instance.folderPathOf(folder);
      if (parent == folder) break;
      folder = parent;
    }

    folder = CoverArtCache.instance.folderPathOf(fileDiskPath);
    final leaf = _leafName(folder);
    if (CoverArtCache.isMusicFolderName(leaf)) {
      folder = CoverArtCache.instance.folderPathOf(folder);
    }
    if (folder.isEmpty || folder == 'disk:' || folder == 'disk:/') {
      return null;
    }
    return folder;
  }

  String _leafName(String path) {
    final normalized = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final idx = normalized.lastIndexOf('/');
    if (idx < 0 || idx == normalized.length - 1) return normalized;
    return normalized.substring(idx + 1);
  }
}
