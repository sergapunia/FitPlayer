import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';

/// Правило: в плейлист можно добавить трек только той же программы.
class PlaylistTrackValidationService {
  const PlaylistTrackValidationService();

  bool canAddTrack(PlaylistModel? play, TrackInPlaylist track) {
    if (play == null) return false;
    if (play.tracks.isEmpty) return true;
    return play.tracks.first.getProgrammName() == track.getProgrammName();
  }

  List<PlaylistModel> filterValidPlaylists(
    List<PlaylistModel> playlists,
    TrackInPlaylist track,
  ) {
    return playlists.where((e) => canAddTrack(e, track)).toList();
  }
}
