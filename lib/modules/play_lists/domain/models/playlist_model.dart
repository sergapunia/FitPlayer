import 'dart:convert';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:flutter/foundation.dart';

class PlaylistModel {
  final String id;
  final String name;
  final List<TrackInPlaylist> tracks;
  PlaylistModel({required this.id, required this.name, required this.tracks});

  PlaylistModel copyWith({
    String? id,
    String? name,
    List<TrackInPlaylist>? tracks,
  }) {
    return PlaylistModel(
      id: id ?? this.id,
      name: name ?? this.name,
      tracks: tracks ?? this.tracks,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'tracks': tracks.map((e) => e.toMap()).toList(),
    };
  }

  factory PlaylistModel.fromMap(Map<String, dynamic> map) {
    return PlaylistModel(
      id: map['id'] ?? [],
      name: map['name'] ?? "",
      tracks:
          List<Map<String, dynamic>>.from(
            (map['tracks'] ?? []),
          ).map((e) => TrackInPlaylist.fromMap(e)).toList(),
    );
  }
  String toJson() => json.encode(toMap());
  factory PlaylistModel.fromJson(String source) =>
      PlaylistModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() => 'PlaylistModel(id: $id, name: $name, tracks: $tracks)';

  @override
  bool operator ==(covariant PlaylistModel other) {
    if (identical(this, other)) return true;

    return other.id == id &&
        other.name == name &&
        listEquals(other.tracks, tracks);
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode ^ tracks.hashCode;
}
