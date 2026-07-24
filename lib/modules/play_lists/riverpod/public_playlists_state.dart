import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/public_playlist_repo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final publicPlaylistsProvider =
    StateNotifierProvider<PublicPlaylistsNotifier, PublicPlaylistsState>(
  (ref) => PublicPlaylistsNotifier(ref: ref),
);

final currentPublicPlaylistProvider = StateProvider<PlaylistModel?>((ref) => null);

class PublicPlaylistsNotifier extends StateNotifier<PublicPlaylistsState> {
  PublicPlaylistsNotifier({required this.ref})
      : _repo = PublicPlaylistRepo(),
        super(const PublicPlaylistsState()) {
    refresh();
  }

  final Ref ref;
  final PublicPlaylistRepo _repo;
  DocumentSnapshot? _lastDoc;

  String? get _uid => ref.read(uidUserFirebase);

  Future<void> refresh() async {
    state = state.copyWith(isRefreshing: true, error: null);
    _lastDoc = null;
    try {
      final page = await _repo.fetchPage(viewerUid: _uid);
      _lastDoc = page.lastDoc;
      state = state.copyWith(
        playlists: page.items,
        hasMore: page.hasMore,
        isRefreshing: false,
        isLoadingMore: false,
        error: null,
      );
    } catch (e, st) {
      log('public playlists refresh error: $e', error: e, stackTrace: st);
      state = state.copyWith(
        isRefreshing: false,
        isLoadingMore: false,
        error: e.toString(),
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isRefreshing) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = await _repo.fetchPage(
        startAfter: _lastDoc,
        viewerUid: _uid,
      );
      if (page.lastDoc != null) {
        _lastDoc = page.lastDoc;
      }
      state = state.copyWith(
        playlists: [...state.playlists, ...page.items],
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (e, st) {
      log('public playlists loadMore error: $e', error: e, stackTrace: st);
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  Future<void> toggleLike(String playlistId) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final result = await _repo.toggleLike(playlistId: playlistId, userId: uid);
      _patchPlaylist(
        playlistId,
        (p) => p.copyWith(
          likesCount: result.likesCount,
          likedByMe: result.likedByMe,
        ),
      );
    } catch (e, st) {
      log('toggleLike error: $e', error: e, stackTrace: st);
    }
  }

  Future<void> toggleSave(String playlistId) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final saved = await _repo.toggleSave(playlistId: playlistId, userId: uid);
      _patchPlaylist(playlistId, (p) => p.copyWith(savedByMe: saved));
    } catch (e, st) {
      log('toggleSave error: $e', error: e, stackTrace: st);
    }
  }

  void _patchPlaylist(
    String id,
    PlaylistModel Function(PlaylistModel) update,
  ) {
    final list = [
      for (final p in state.playlists)
        if (p.id == id) update(p) else p,
    ];
    state = state.copyWith(playlists: list);
    final current = ref.read(currentPublicPlaylistProvider);
    if (current?.id == id) {
      ref.read(currentPublicPlaylistProvider.notifier).state = update(current!);
    }
  }
}

class PublicPlaylistsState {
  final List<PlaylistModel> playlists;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasMore;
  final String? error;

  const PublicPlaylistsState({
    this.playlists = const [],
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  PublicPlaylistsState copyWith({
    List<PlaylistModel>? playlists,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
  }) {
    return PublicPlaylistsState(
      playlists: playlists ?? this.playlists,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }
}
