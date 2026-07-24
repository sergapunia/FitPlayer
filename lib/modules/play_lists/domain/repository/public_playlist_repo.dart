import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';

class PublicPlaylistsPage {
  final List<PlaylistModel> items;
  final DocumentSnapshot? lastDoc;
  final bool hasMore;

  const PublicPlaylistsPage({
    required this.items,
    required this.lastDoc,
    required this.hasMore,
  });
}

/// Firestore: `PublicPlaylists`, лайки и закладки пользователя.
class PublicPlaylistRepo {
  PublicPlaylistRepo({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  static const String collection = 'PublicPlaylists';
  static const int pageSize = 15;

  CollectionReference<Map<String, dynamic>> get _playlists =>
      _db.collection(collection);

  DocumentReference<Map<String, dynamic>> _likeRef(String playlistId, String uid) =>
      _playlists.doc(playlistId).collection('likes').doc(uid);

  DocumentReference<Map<String, dynamic>> _savedRef(String uid, String playlistId) =>
      _db.collection('Users').doc(uid).collection('savedPlaylists').doc(playlistId);

  Future<void> publish(PlaylistModel playlist, {
    required String ownerId,
    required String ownerName,
  }) async {
    final data = playlist.toFirestorePublic(
      ownerId: ownerId,
      ownerName: ownerName,
    );
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();

    final existing = await _playlists.doc(playlist.id).get();
    if (existing.exists) {
      data.remove('createdAt');
      // не затираем likesCount с сервера
      final remoteLikes = (existing.data()?['likesCount'] as num?)?.toInt();
      if (remoteLikes != null) {
        data['likesCount'] = remoteLikes;
      }
    } else {
      data['likesCount'] = 0;
    }
    await _playlists.doc(playlist.id).set(data, SetOptions(merge: true));
  }

  Future<void> unpublish(String playlistId) async {
    await _playlists.doc(playlistId).delete();
  }

  Future<PlaylistModel?> getById(String playlistId, {String? viewerUid}) async {
    final snap = await _playlists.doc(playlistId).get();
    if (!snap.exists || snap.data() == null) return null;
    final liked = viewerUid == null
        ? false
        : (await _likeRef(playlistId, viewerUid).get()).exists;
    final saved = viewerUid == null
        ? false
        : (await _savedRef(viewerUid, playlistId).get()).exists;
    return PlaylistModel.fromFirestore(
      snap.data()!,
      likedByMe: liked,
      savedByMe: saved,
    );
  }

  Future<PublicPlaylistsPage> fetchPage({
    DocumentSnapshot? startAfter,
    String? viewerUid,
  }) async {
    Query<Map<String, dynamic>> query = _playlists
        .orderBy('updatedAt', descending: true)
        .limit(pageSize);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snap = await query.get();
    final docs = snap.docs;
    final items = <PlaylistModel>[];

    for (final doc in docs) {
      final data = doc.data();
      var liked = false;
      var saved = false;
      if (viewerUid != null) {
        liked = (await _likeRef(doc.id, viewerUid).get()).exists;
        saved = (await _savedRef(viewerUid, doc.id).get()).exists;
      }
      items.add(
        PlaylistModel.fromFirestore(
          {...data, 'id': data['id'] ?? doc.id},
          likedByMe: liked,
          savedByMe: saved,
        ),
      );
    }

    return PublicPlaylistsPage(
      items: items,
      lastDoc: docs.isEmpty ? startAfter : docs.last,
      hasMore: docs.length >= pageSize,
    );
  }

  /// Лайк / анлайк. Возвращает новый [likesCount] и [likedByMe].
  Future<({int likesCount, bool likedByMe})> toggleLike({
    required String playlistId,
    required String userId,
  }) async {
    final playlistRef = _playlists.doc(playlistId);
    final likeRef = _likeRef(playlistId, userId);

    return _db.runTransaction((tx) async {
      final likeSnap = await tx.get(likeRef);
      final playlistSnap = await tx.get(playlistRef);
      if (!playlistSnap.exists) {
        throw StateError('Плейлист не найден');
      }
      final current = (playlistSnap.data()?['likesCount'] as num?)?.toInt() ?? 0;
      if (likeSnap.exists) {
        tx.delete(likeRef);
        final next = current > 0 ? current - 1 : 0;
        tx.update(playlistRef, {
          'likesCount': next,
        });
        return (likesCount: next, likedByMe: false);
      } else {
        tx.set(likeRef, {
          'userId': userId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        final next = current + 1;
        tx.update(playlistRef, {
          'likesCount': next,
        });
        return (likesCount: next, likedByMe: true);
      }
    });
  }

  Future<bool> toggleSave({
    required String playlistId,
    required String userId,
  }) async {
    final ref = _savedRef(userId, playlistId);
    final snap = await ref.get();
    if (snap.exists) {
      await ref.delete();
      return false;
    }
    await ref.set({
      'playlistId': playlistId,
      'savedAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  Future<int?> getRemoteLikesCount(String playlistId) async {
    final snap = await _playlists.doc(playlistId).get();
    if (!snap.exists) return null;
    return (snap.data()?['likesCount'] as num?)?.toInt() ?? 0;
  }
}
