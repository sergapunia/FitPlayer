import 'dart:convert';

import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:flutter/foundation.dart';

class PlaylistModel {
  final String id;
  final String name;
  final List<TrackInPlaylist> tracks;
  final bool isPublic;
  final int likesCount;
  final String? ownerId;
  final String? ownerName;
  final int updatedAtMs;
  final bool likedByMe;
  final bool savedByMe;
  /// Id публичного оригинала, если плейлист импортирован из публичных.
  final String? sourcePublicId;

  PlaylistModel({
    required this.id,
    required this.name,
    required this.tracks,
    this.isPublic = false,
    this.likesCount = 0,
    this.ownerId,
    this.ownerName,
    this.updatedAtMs = 0,
    this.likedByMe = false,
    this.savedByMe = false,
    this.sourcePublicId,
  });

  int get tracksCount => tracks.length;

  PlaylistModel copyWith({
    String? id,
    String? name,
    List<TrackInPlaylist>? tracks,
    bool? isPublic,
    int? likesCount,
    String? ownerId,
    String? ownerName,
    int? updatedAtMs,
    bool? likedByMe,
    bool? savedByMe,
    String? sourcePublicId,
  }) {
    return PlaylistModel(
      id: id ?? this.id,
      name: name ?? this.name,
      tracks: tracks ?? this.tracks,
      isPublic: isPublic ?? this.isPublic,
      likesCount: likesCount ?? this.likesCount,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      likedByMe: likedByMe ?? this.likedByMe,
      savedByMe: savedByMe ?? this.savedByMe,
      sourcePublicId: sourcePublicId ?? this.sourcePublicId,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'tracks': tracks.map((e) => e.toMap()).toList(),
      'isPublic': isPublic,
      'likesCount': likesCount,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'updatedAtMs': updatedAtMs,
      if (sourcePublicId != null) 'sourcePublicId': sourcePublicId,
    };
  }

  /// Документ Firestore `PublicPlaylists/{id}`.
  Map<String, dynamic> toFirestorePublic({
    required String ownerId,
    required String ownerName,
  }) {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'tracks': tracks.map((e) => e.toMap()).toList(),
      'tracksCount': tracks.length,
      'isPublic': true,
      'likesCount': likesCount,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory PlaylistModel.fromMap(Map<String, dynamic> map) {
    return PlaylistModel(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      tracks: List<Map<String, dynamic>>.from(
        (map['tracks'] ?? []),
      ).map((e) => TrackInPlaylist.fromMap(e)).toList(),
      isPublic: map['isPublic'] == true,
      likesCount: (map['likesCount'] as num?)?.toInt() ?? 0,
      ownerId: map['ownerId']?.toString(),
      ownerName: map['ownerName']?.toString(),
      updatedAtMs: (map['updatedAtMs'] as num?)?.toInt() ?? 0,
      likedByMe: map['likedByMe'] == true,
      savedByMe: map['savedByMe'] == true,
      sourcePublicId: map['sourcePublicId']?.toString(),
    );
  }

  factory PlaylistModel.fromFirestore(
    Map<String, dynamic> map, {
    bool likedByMe = false,
    bool savedByMe = false,
  }) {
    return PlaylistModel.fromMap({
      ...map,
      'likedByMe': likedByMe,
      'savedByMe': savedByMe,
    });
  }

  String toJson() => json.encode(toMap());
  factory PlaylistModel.fromJson(String source) =>
      PlaylistModel.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() =>
      'PlaylistModel(id: $id, name: $name, isPublic: $isPublic, likes: $likesCount, tracks: ${tracks.length})';

  @override
  bool operator ==(covariant PlaylistModel other) {
    if (identical(this, other)) return true;
    return other.id == id &&
        other.name == name &&
        other.isPublic == isPublic &&
        other.likesCount == likesCount &&
        other.likedByMe == likedByMe &&
        other.savedByMe == savedByMe &&
        listEquals(other.tracks, tracks);
  }

  @override
  int get hashCode =>
      id.hashCode ^
      name.hashCode ^
      isPublic.hashCode ^
      likesCount.hashCode ^
      tracks.hashCode;
}
