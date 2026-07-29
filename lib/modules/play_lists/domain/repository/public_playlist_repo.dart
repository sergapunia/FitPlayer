import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';

enum PublicPlaylistSort {
  newest,
  popular,
}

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

  DocumentReference<Map<String, dynamic>> _likeRef(
    String playlistId,
    String uid,
  ) =>
      _playlists.doc(playlistId).collection('likes').doc(uid);

  DocumentReference<Map<String, dynamic>> _savedRef(
    String uid,
    String playlistId,
  ) =>
      _db.collection('Users').doc(uid).collection('savedPlaylists').doc(playlistId);

  Future<void> publish(
    PlaylistModel playlist, {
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
      final remoteLikes = (existing.data()?['likesCount'] as num?)?.toInt();
      data['likesCount'] = remoteLikes ?? 0;
    } else {
      // После unpublish документ удалён, но likes/ могли остаться — чистим.
      await _deleteSubcollection(_playlists.doc(playlist.id).collection('likes'));
      data['likesCount'] = 0;
    }
    await _playlists.doc(playlist.id).set(data, SetOptions(merge: true));
  }

  Future<void> unpublish(String playlistId) async {
    await _deleteSubcollection(_playlists.doc(playlistId).collection('likes'));
    await _playlists.doc(playlistId).delete();
  }

  Future<void> _deleteSubcollection(
    CollectionReference<Map<String, dynamic>> ref,
  ) async {
    const batchSize = 100;
    while (true) {
      final snap = await ref.limit(batchSize).get();
      if (snap.docs.isEmpty) break;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      if (snap.docs.length < batchSize) break;
    }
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
    final data = snap.data()!;
    final ownerId = data['ownerId']?.toString();
    final nicks = await _telegramNicksForOwners(
      ownerId == null ? const <String>[] : [ownerId],
    );
    final nick = ownerId == null ? null : nicks[ownerId];
    return PlaylistModel.fromFirestore(
      {
        ...data,
        if (nick != null) 'ownerName': nick,
      },
      likedByMe: liked,
      savedByMe: saved,
    );
  }

  /// Актуальные ники Telegram авторов (Users.telegramNick).
  Future<Map<String, String>> _telegramNicksForOwners(
    Iterable<String> ownerIds,
  ) async {
    final unique = ownerIds.where((e) => e.isNotEmpty).toSet();
    if (unique.isEmpty) return {};
    final result = <String, String>{};
    await Future.wait(
      unique.map((id) async {
        final snap = await _db.collection('Users').doc(id).get();
        final raw = snap.data()?['telegramNick']?.toString().trim() ?? '';
        if (raw.isNotEmpty && raw != '@') {
          result[id] = raw.startsWith('@') ? raw : '@$raw';
        }
      }),
    );
    return result;
  }

  /// Обновляет отображаемое имя автора во всех его публичных плейлистах.
  Future<void> updateOwnerNameForUser({
    required String ownerId,
    required String ownerName,
  }) async {
    final snap = await _playlists.where('ownerId', isEqualTo: ownerId).get();
    if (snap.docs.isEmpty) return;
    const chunk = 400;
    for (var i = 0; i < snap.docs.length; i += chunk) {
      final batch = _db.batch();
      final end = (i + chunk < snap.docs.length) ? i + chunk : snap.docs.length;
      for (final doc in snap.docs.sublist(i, end)) {
        batch.update(doc.reference, {'ownerName': ownerName});
      }
      await batch.commit();
    }
  }

  Future<PublicPlaylistsPage> fetchPage({
    DocumentSnapshot? startAfter,
    String? viewerUid,
    PublicPlaylistSort sort = PublicPlaylistSort.newest,
  }) async {
    final orderField =
        sort == PublicPlaylistSort.popular ? 'likesCount' : 'updatedAt';
    Query<Map<String, dynamic>> query =
        _playlists.orderBy(orderField, descending: true).limit(pageSize);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snap = await query.get();
    final docs = snap.docs;
    final ownerIds = docs
        .map((d) => d.data()['ownerId']?.toString() ?? '')
        .where((e) => e.isNotEmpty);
    final nicks = await _telegramNicksForOwners(ownerIds);

    final items = <PlaylistModel>[];

    for (final doc in docs) {
      final data = doc.data();
      var liked = false;
      var saved = false;
      final ownerId = data['ownerId']?.toString();
      if (viewerUid != null) {
        final isOwner = ownerId == viewerUid;
        if (!isOwner) {
          liked = (await _likeRef(doc.id, viewerUid).get()).exists;
        }
        saved = (await _savedRef(viewerUid, doc.id).get()).exists;
      }
      final nick = ownerId == null ? null : nicks[ownerId];
      items.add(
        PlaylistModel.fromFirestore(
          {
            ...data,
            'id': data['id'] ?? doc.id,
            if (nick != null) 'ownerName': nick,
          },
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
      final ownerId = playlistSnap.data()?['ownerId']?.toString();
      if (ownerId != null && ownerId == userId) {
        throw StateError('Нельзя лайкать свой плейлист');
      }
      final current =
          (playlistSnap.data()?['likesCount'] as num?)?.toInt() ?? 0;
      if (likeSnap.exists) {
        tx.delete(likeRef);
        final next = current > 0 ? current - 1 : 0;
        tx.update(playlistRef, {'likesCount': next});
        return (likesCount: next, likedByMe: false);
      } else {
        tx.set(likeRef, {
          'userId': userId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        final next = current + 1;
        tx.update(playlistRef, {'likesCount': next});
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

  Future<void> setSaved({
    required String playlistId,
    required String userId,
    required bool saved,
  }) async {
    final ref = _savedRef(userId, playlistId);
    if (saved) {
      await ref.set({
        'playlistId': playlistId,
        'savedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }

  Future<int?> getRemoteLikesCount(String playlistId) async {
    final snap = await _playlists.doc(playlistId).get();
    if (!snap.exists) return null;
    return (snap.data()?['likesCount'] as num?)?.toInt() ?? 0;
  }
}
