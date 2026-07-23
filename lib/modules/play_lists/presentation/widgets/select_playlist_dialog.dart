import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/dialog_add_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SelectPlaylistDialog extends ConsumerStatefulWidget {
  const SelectPlaylistDialog({super.key, required this.resourse});
  final DiskResource resourse;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _SelectPlaylistDialogState();
}

class _SelectPlaylistDialogState extends ConsumerState<SelectPlaylistDialog> {
  Future<void> download() async {
    // await DownloaderUseCase.downloadFileYandex(context, widget.item);
    ref
        .read(playlistProvider.notifier)
        .downloadTrackAndAddMultyPlaylists(
          context,
          selectedIds,
          widget.resourse,
        );
  }

  List<String> selectedIds = [];

  @override
  Widget build(BuildContext context) {
    PlaylistsState state = ref.watch(playlistProvider);
    List<PlaylistModel> currentPlays = ref
        .read(playlistProvider.notifier)
        .getPlaylistsValidateForTrack(
          TrackInPlaylist(
            name: widget.resourse.name,
            path: PathService.extractRelativeFolderPath(widget.resourse.path),
          ),
        );
    return AlertDialog(
      title: Text("Добавить трек в плейлист?", textAlign: TextAlign.center),
      content:
          currentPlays.isEmpty
              ? emptyBody()
              : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: currentPlays.map((e) => playlistItem(e)).toList(),
                ),
              ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: Text(
            "Отмена",
            style: TextStyle(color: Colors.grey.withAlpha(150)),
          ),
        ),
        IconButton(
          onPressed: () {
            download();
            Navigator.pop(context);
          },
          icon: Icon(Icons.download, color: Colors.orange.shade700),
        ),
      ],
    );
  }

  Widget emptyBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "Нет доступных плейлистов.",
          style: TextStyle(color: Colors.grey.withAlpha(150)),
        ),
        ElevatedButton(
          onPressed: () {
            DialogService.showMyDialog(context, (dContext)=>DialogAddPlaylist());
          },
          child: Row(
            children: [
              Text(
                "Создать плейлист",
                style: TextStyle(color: Colors.orange.shade700),
              ),
              Icon(Icons.add, color: Colors.orange.shade700),
            ],
          ),
        ),
      ],
    );
  }

  Widget playlistItem(PlaylistModel play) {
    bool selected = selectedIds.contains(play.id);
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.grey.withAlpha(50),
      ),
      child: Row(
        children: [
          Checkbox(
            value: selected,
            onChanged: (v) {
              if (mounted) {
                setState(() {
                  selected
                      ? selectedIds.remove(play.id)
                      : selectedIds.add(play.id);
                });
              }
            },
          ),
          Text(play.name),
        ],
      ),
    );
  }
}
