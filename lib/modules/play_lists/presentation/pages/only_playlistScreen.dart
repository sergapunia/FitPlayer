import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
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
        body: Column(children: [title(play), Expanded(child: body(play))]),
      ),
    );
  }

  Widget title(PlaylistModel? play) {
    return Row(
      children: [
        IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: Icon(Icons.arrow_back),
        ),
        Expanded(
          child: Center(
            child: Text(
              play?.name ?? "",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  Widget body(PlaylistModel? play) {
    List<LocalFileInfo> files = LocalFilesUseCase.sortLocalFilesByNumbers(
      play == null
          ? []
          : ref.read(playlistProvider).localFilesForPlay[play.id] ?? [],
    );
    return play == null
        ? Center(child: Text("Плейлист не выбран."))
        : files.isEmpty
        ? Center(
          child: Text(
            "Не добавлено ни одного трека.",
            style: TextStyle(color: Colors.grey.withAlpha(50)),
          ),
        )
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
