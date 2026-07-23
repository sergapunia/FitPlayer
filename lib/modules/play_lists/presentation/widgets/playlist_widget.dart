import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/current_playlist_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlaylistWidget extends ConsumerStatefulWidget {
  const PlaylistWidget({super.key, required this.play, required this.index});
  final int index;
  final PlaylistModel play;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _PlaylistWidgetState();
}

class _PlaylistWidgetState extends ConsumerState<PlaylistWidget> {
  void toPlaylist() {
    ref.read(currentPlaylistState.notifier).update((o) => widget.play);
    toOnlyPlaylistScreen(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsGeometry.only(bottom: 12),
      child: InkWell(
        onTap: () {
          toPlaylist();
        },
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.grey.withAlpha(50),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Center(
                      child: Text(
                        widget.play.name,
                        style: TextStyle(
                          fontSize: 26,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  PopupMenuButton(
                    child: Icon(Icons.more_vert),
                    itemBuilder:
                        (context) => [
                          PopupMenuItem(
                            child: Text("Удалить"),
                            onTap: () {
                              ref
                                  .read(playlistProvider.notifier)
                                  .removePlaylist(widget.play.id);
                            },
                          ),
                        ],
                  ),
                ],
              ),
              Row(
                children: [
                  Icon(Icons.list),
                  Text(
                    "${(ref.read(playlistProvider).localFilesForPlay[widget.play.id] ?? []).length}",
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
