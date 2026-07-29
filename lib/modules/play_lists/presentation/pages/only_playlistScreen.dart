import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/local_files_use_case.dart';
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
  @override
  Widget build(BuildContext context) {
    PlaylistModel? play = ref.watch(currentPlaylistState);
    return SafeArea(
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(children: [title(play), Expanded(child: body(play))]),
      ),
    );
  }

  Widget title(PlaylistModel? play) {
    return AppHeaderBar(
      title: play?.name ?? '',
      onBack: () => Navigator.pop(context),
    );
  }

  Widget body(PlaylistModel? play) {
    List<LocalFileInfo> files = LocalFilesUseCase.sortLocalFilesByNumbers(
      play == null
          ? []
          : ref.read(playlistProvider).localFilesForPlay[play.id] ?? [],
    );
    return play == null
        ? const AppEmptyState(message: 'Плейлист не выбран.')
        : files.isEmpty
        ? const AppEmptyState(message: 'Не добавлено ни одного трека.')
        : ListView.builder(
          itemCount: files.length,
          itemBuilder: (context, i) {
            return ItemLocalFile(
              file: files[i],
              functionDelete: () {
                ref
                    .read(playlistProvider.notifier)
                    .removeTrackFromPlaylist(
                      play.id,
                      TrackInPlaylist(
                        name: files[i].name,
                        path: PathService.extractRelativeFolderPath(
                          files[i].path,
                        ),
                      ),
                    );
              },
              playAudioCallback: () {
                ref
                    .read(audioPlayerProvider.notifier)
                    .playAudiosForLocalDir(files, i);
              },
            );
          },
        );
  }
}
