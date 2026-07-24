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
  ConsumerState<PlaylistWidget> createState() => _PlaylistWidgetState();
}

class _PlaylistWidgetState extends ConsumerState<PlaylistWidget> {
  void toPlaylist() {
    ref.read(currentPlaylistState.notifier).update((o) => widget.play);
    toOnlyPlaylistScreen(context);
  }

  Future<void> _togglePublic(bool makePublic) async {
    try {
      await ref
          .read(playlistProvider.notifier)
          .setPlaylistPublic(widget.play.id, makePublic);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            makePublic
                ? 'Плейлист опубликован'
                : 'Плейлист скрыт из публичных',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localCount =
        (ref.watch(playlistProvider).localFilesForPlay[widget.play.id] ?? [])
            .length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: toPlaylist,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.grey.withAlpha(50),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  if (widget.play.isPublic) ...[
                    const Icon(Icons.public, color: Colors.blueGrey, size: 22),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      widget.play.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'delete') {
                        ref
                            .read(playlistProvider.notifier)
                            .removePlaylist(widget.play.id);
                      } else if (value == 'public_on') {
                        _togglePublic(true);
                      } else if (value == 'public_off') {
                        _togglePublic(false);
                      }
                    },
                    itemBuilder: (context) => [
                      if (!widget.play.isPublic)
                        const PopupMenuItem(
                          value: 'public_on',
                          child: Text('Сделать публичным'),
                        ),
                      if (widget.play.isPublic)
                        const PopupMenuItem(
                          value: 'public_off',
                          child: Text('Скрыть из публичных'),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Удалить'),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.list),
                  Text('$localCount'),
                  if (widget.play.isPublic) ...[
                    const SizedBox(width: 16),
                    const Icon(Icons.favorite_border, size: 18),
                    const SizedBox(width: 4),
                    Text('${widget.play.likesCount}'),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
