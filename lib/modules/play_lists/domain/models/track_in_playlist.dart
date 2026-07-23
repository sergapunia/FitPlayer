import 'dart:convert';

import 'package:fitplayer_flutter/core/domain/services/path_service.dart';

class TrackInPlaylist {
  final String name;
  final String path;
  TrackInPlaylist({required this.name, required this.path});



  bool chekOnlyProgrammWithAnyTrack(TrackInPlaylist anyTrack) {
    return anyTrack.getProgrammName() == getProgrammName();
  }

  String getProgrammName() {
    return path.split('/').first;
  }

  factory TrackInPlaylist.externalPath(String name, String path) {
    return TrackInPlaylist(
      name: name,
      path: PathService.extractRelativeFolderPath(path),
    );
  }

  TrackInPlaylist copyWith({String? name, String? path}) {
    return TrackInPlaylist(name: name ?? this.name, path: path ?? this.path);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{'name': name, 'path': path};
  }

  factory TrackInPlaylist.fromMap(Map<String, dynamic> map) {
    return TrackInPlaylist(
      name: map['name'] as String,
      path: map['path'] as String,
    );
  }

  String toJson() => json.encode(toMap());

  factory TrackInPlaylist.fromJson(String source) =>
      TrackInPlaylist.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() => 'TrackInPlaylist(name: $name, path: $path)';

  @override
  bool operator ==(covariant TrackInPlaylist other) {
    if (identical(this, other)) return true;

    return other.name == name && other.path == path;
  }

  @override
  int get hashCode => name.hashCode ^ path.hashCode;
}
