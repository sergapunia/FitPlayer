import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/dialog_rename_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/playlist_track_tile.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/current_playlist_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OnlyPlaylistscreen extends ConsumerStatefulWidget {
  const OnlyPlaylistscreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _OnlyPlaylistscreenState();
}

class _OnlyPlaylistscreenState extends ConsumerState<OnlyPlaylistscreen> {
  bool _ensuringDownloads = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureTracks());
  }

  PlaylistModel? _resolvePlay() {
    final current = ref.watch(currentPlaylistState);
    if (current == null) return null;
    for (final p in ref.watch(playlistProvider).playlists) {
      if (p.id == current.id) return p;
    }
    return current;
  }

  Future<void> _ensureTracks() async {
    final play = ref.read(currentPlaylistState);
    if (play == null || play.tracks.isEmpty || _ensuringDownloads) return;
    final local =
        ref.read(playlistProvider).localFilesForPlay[play.id] ?? const [];
    if (local.length >= play.tracks.length) return;

    setState(() => _ensuringDownloads = true);
    try {
      await ref
          .read(playlistProvider.notifier)
          .ensurePlaylistTracksDownloaded(play.id);
    } finally {
      if (mounted) setState(() => _ensuringDownloads = false);
    }
  }

  LocalFileInfo? _fileFor(TrackInPlaylist track, List<LocalFileInfo> files) {
    final needle = track.path.isEmpty
        ? track.name
        : '${track.path.replaceAll('\\', '/')}/${track.name}';
    for (final f in files) {
      final norm = f.path.replaceAll('\\', '/');
      if (norm.endsWith(needle)) return f;
    }
    for (final f in files) {
      if (f.name == track.name) return f;
    }
    return null;
  }

  List<LocalFileInfo> _orderedLocalFiles(
    PlaylistModel play,
    List<LocalFileInfo> files,
  ) {
    final ordered = <LocalFileInfo>[];
    for (final track in play.tracks) {
      final file = _fileFor(track, files);
      if (file != null) ordered.add(file);
    }
    return ordered;
  }

  Future<void> _rename(PlaylistModel play) async {
    await DialogService.showMyDialog(
      context,
      (_) => DialogRenamePlaylist(
        playlistId: play.id,
        currentName: play.name,
      ),
    );
  }

  Future<void> _onReorder(PlaylistModel play, int oldIndex, int newIndex) async {
    if (oldIndex < newIndex) newIndex -= 1;
    await ref
        .read(playlistProvider.notifier)
        .reorderTracks(play.id, oldIndex, newIndex);
  }

  Future<void> _removeTrack(PlaylistModel play, TrackInPlaylist track) async {
    await ref
        .read(playlistProvider.notifier)
        .removeTrackFromPlaylist(play.id, track);
    if (!mounted) return;
    final updated = _resolvePlay();
    if (updated != null &&
        updated.isPublic == false &&
        play.isPublic &&
        updated.tracks.isEmpty) {
      AppSnack.show(
        context,
        'Плейлист скрыт из публичных — не осталось треков',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final play = _resolvePlay();
    return SafeArea(
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            title(play),
            if (play != null && play.tracks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  0,
                  AppSpacing.page,
                  AppSpacing.xs,
                ),
                child: Text(
                  'Удерживайте ≡ чтобы изменить порядок. Удаление убирает трек только из плейлиста.',
                  style: AppTypography.caption,
                ),
              ),
            Expanded(child: body(play)),
          ],
        ),
      ),
    );
  }

  Widget title(PlaylistModel? play) {
    return AppHeaderBar(
      title: play?.name ?? '',
      onBack: () => Navigator.pop(context),
      trailing: play == null
          ? null
          : IconButton(
              tooltip: 'Переименовать',
              onPressed: () => _rename(play),
              icon: Icon(
                Icons.edit_outlined,
                color: AppColors.ink,
                size: 20,
              ),
            ),
    );
  }

  Widget body(PlaylistModel? play) {
    if (play == null) {
      return const AppEmptyState(message: 'Плейлист не выбран.');
    }

    final files =
        ref.watch(playlistProvider).localFilesForPlay[play.id] ?? const [];

    if (_ensuringDownloads && play.tracks.isNotEmpty && files.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (play.tracks.isEmpty) {
      return const AppEmptyState(message: 'Не добавлено ни одного трека.');
    }

    final orderedPlayable = _orderedLocalFiles(play, files);

    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: play.tracks.length,
      onReorder: (oldIndex, newIndex) => _onReorder(play, oldIndex, newIndex),
      itemBuilder: (context, i) {
        final track = play.tracks[i];
        final file = _fileFor(track, files);
        return PlaylistTrackTile(
          key: ValueKey('${play.id}-${track.path}/${track.name}'),
          track: track,
          file: file,
          index: i,
          onRemove: () => _removeTrack(play, track),
          onPlay: file == null
              ? null
              : () {
                  final playIndex = orderedPlayable.indexWhere(
                    (f) => f.path == file.path,
                  );
                  if (playIndex < 0) return;
                  ref
                      .read(audioPlayerProvider.notifier)
                      .playAudiosForLocalDir(orderedPlayable, playIndex);
                },
        );
      },
    );
  }
}
