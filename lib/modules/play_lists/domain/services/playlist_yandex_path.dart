import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';

/// Связка плейлист ↔ Яндекс.Диск по относительному path + name файла.
class PlaylistYandexPath {
  static String toDiskPath(TrackInPlaylist track) {
    final folder = track.path.trim();
    if (folder.isEmpty) {
      return 'disk:/$baseFolderYandex/${track.name}';
    }
    return 'disk:/$baseFolderYandex/$folder/${track.name}';
  }

  static DiskResource toDiskResource(TrackInPlaylist track) {
    return DiskResource(
      name: track.name,
      path: toDiskPath(track),
      type: 'file',
      size: 0,
      modified: DateTime.now(),
    );
  }

  static List<DiskResource> toDiskResources(List<TrackInPlaylist> tracks) {
    return tracks.map(toDiskResource).toList();
  }
}
