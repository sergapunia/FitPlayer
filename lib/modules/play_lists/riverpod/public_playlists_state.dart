import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/public_playlist_repo.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final publicPlaylistsProvider =
    StateNotifierProvider<PublicPlaylistsNotifier, PublicPlaylistsState>(
  (ref) => PublicPlaylistsNotifier(ref: ref),
);

final currentPublicPlaylistProvider =
    StateProvider<PlaylistModel?>((ref) => null);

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
      final page = await _repo.fetchPage(
        viewerUid: _uid,
        sort: state.sort,
      );
      _lastDoc = page.lastDoc;
      state = state.copyWith(
        playlists: _withLocalSavedFlags(page.items),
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

  Future<void> setSort(PublicPlaylistSort sort) async {
    if (state.sort == sort) return;
    state = state.copyWith(sort: sort);
    await refresh();
  }

  Future<void> toggleSort() async {
    final next = state.sort == PublicPlaylistSort.newest
        ? PublicPlaylistSort.popular
        : PublicPlaylistSort.newest;
    await setSort(next);
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isRefreshing) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = await _repo.fetchPage(
        startAfter: _lastDoc,
        viewerUid: _uid,
        sort: state.sort,
      );
      if (page.lastDoc != null) {
        _lastDoc = page.lastDoc;
      }
      state = state.copyWith(
        playlists: [
          ...state.playlists,
          ..._withLocalSavedFlags(page.items),
        ],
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
    PlaylistModel? play;
    for (final p in state.playlists) {
      if (p.id == playlistId) {
        play = p;
        break;
      }
    }
    play ??= ref.read(currentPublicPlaylistProvider);
    if (play != null && play.ownerId == uid) return;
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

  /// Закладка: добавить в «Мои» + пометить saved; повторный тап — снять закладку.
  Future<void> toggleSaveAndImport(PlaylistModel play) async {
    final uid = _uid;
    if (uid == null) return;
    if (play.ownerId != null && play.ownerId == uid) return;
    if (state.importingIds.contains(play.id)) return;
    try {
      if (play.savedByMe) {
        await _repo.setSaved(playlistId: play.id, userId: uid, saved: false);
        _patchPlaylist(play.id, (p) => p.copyWith(savedByMe: false));
        return;
      }
      state = state.copyWith(
        importingIds: {...state.importingIds, play.id},
      );
      await ref.read(playlistProvider.notifier).importPublicPlaylist(play);
      await _repo.setSaved(playlistId: play.id, userId: uid, saved: true);
      _patchPlaylist(play.id, (p) => p.copyWith(savedByMe: true));
    } catch (e, st) {
      log('toggleSaveAndImport error: $e', error: e, stackTrace: st);
    } finally {
      if (state.importingIds.contains(play.id)) {
        final next = {...state.importingIds}..remove(play.id);
        state = state.copyWith(importingIds: next);
      }
    }
  }

  Future<void> toggleSave(String playlistId) async {
    PlaylistModel? play;
    for (final p in state.playlists) {
      if (p.id == playlistId) {
        play = p;
        break;
      }
    }
    play ??= ref.read(currentPublicPlaylistProvider);
    if (play == null || play.id != playlistId) return;
    await toggleSaveAndImport(play);
  }

  void removeFromList(String playlistId) {
    state = state.copyWith(
      playlists: state.playlists.where((p) => p.id != playlistId).toList(),
    );
    final current = ref.read(currentPublicPlaylistProvider);
    if (current?.id == playlistId) {
      ref.read(currentPublicPlaylistProvider.notifier).state = null;
    }
  }

  /// Подставляет актуальный ник автора в уже загруженный список.
  void applyOwnerName(String ownerId, String ownerName) {
    state = state.copyWith(
      playlists: [
        for (final p in state.playlists)
          if (p.ownerId == ownerId) p.copyWith(ownerName: ownerName) else p,
      ],
    );
    final current = ref.read(currentPublicPlaylistProvider);
    if (current != null && current.ownerId == ownerId) {
      ref.read(currentPublicPlaylistProvider.notifier).state =
          current.copyWith(ownerName: ownerName);
    }
  }

  /// Учитывает локально импортированные / свои публичные.
  List<PlaylistModel> _withLocalSavedFlags(List<PlaylistModel> items) {
    final mine = ref.read(playlistProvider).playlists;
    final importedIds = <String>{
      for (final p in mine)
        if (p.sourcePublicId != null) p.sourcePublicId!,
      for (final p in mine) p.id,
    };
    return [
      for (final p in items)
        if (importedIds.contains(p.id) && !p.savedByMe)
          p.copyWith(savedByMe: true)
        else
          p,
    ];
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
  final PublicPlaylistSort sort;
  final Set<String> importingIds;

  const PublicPlaylistsState({
    this.playlists = const [],
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
    this.sort = PublicPlaylistSort.popular,
    this.importingIds = const {},
  });

  PublicPlaylistsState copyWith({
    List<PlaylistModel>? playlists,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasMore,
    String? error,
    PublicPlaylistSort? sort,
    Set<String>? importingIds,
  }) {
    return PublicPlaylistsState(
      playlists: playlists ?? this.playlists,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
      sort: sort ?? this.sort,
      importingIds: importingIds ?? this.importingIds,
    );
  }
}
