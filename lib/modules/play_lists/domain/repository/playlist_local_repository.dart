import 'dart:convert';

import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';

class PlaylistLocalRepository {
  static const String keyShared = 'playlists';

  List<PlaylistModel> loadPlaylists() {
    final data = SharedService.pref.getStringList(keyShared) ?? [];
    return data
        .map(
          (e) =>
              PlaylistModel.fromMap(Map<String, dynamic>.from(jsonDecode(e))),
        )
        .toList();
  }

  Future<void> savePlaylists(List<PlaylistModel> plays) async {
    await SharedService.pref.setStringList(
      keyShared,
      plays.map((e) => jsonEncode(e.toMap())).toList(),
    );
  }
}
