import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_yandex_path.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

class PublicPlaylistDetailScreen extends ConsumerWidget {
  const PublicPlaylistDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final play = ref.watch(currentPublicPlaylistProvider);
    if (play == null) {
      return const Scaffold(
        body: Center(child: Text('Плейлист не выбран')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(play.name),
        actions: [
          IconButton(
            tooltip: 'Лайк',
            onPressed: () =>
                ref.read(publicPlaylistsProvider.notifier).toggleLike(play.id),
            icon: Icon(
              play.likedByMe ? Icons.favorite : Icons.favorite_border,
              color: play.likedByMe ? Colors.red : null,
            ),
          ),
          IconButton(
            tooltip: play.savedByMe ? 'Убрать закладку' : 'В закладки',
            onPressed: () =>
                ref.read(publicPlaylistsProvider.notifier).toggleSave(play.id),
            icon: Icon(
              play.savedByMe ? Icons.bookmark : Icons.bookmark_border,
              color: play.savedByMe ? Colors.orange : null,
            ),
          ),
          IconButton(
            tooltip: 'Поделиться',
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(
                  text:
                      'Плейлист «${play.name}» в FitPlayer'
                      '${play.ownerName != null ? ' от ${play.ownerName}' : ''}',
                ),
              );
            },
            icon: const Icon(Icons.share),
          ),
          IconButton(
            tooltip: 'Добавить себе',
            onPressed: () async {
              await ref
                  .read(playlistProvider.notifier)
                  .importPublicPlaylist(play);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Плейлист добавлен в «Мои»')),
              );
            },
            icon: const Icon(Icons.playlist_add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                const Icon(Icons.public, size: 18, color: Colors.blueGrey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    play.ownerName ?? 'Пользователь',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                ),
                Icon(
                  play.likedByMe ? Icons.favorite : Icons.favorite_border,
                  size: 16,
                  color: play.likedByMe ? Colors.red : null,
                ),
                const SizedBox(width: 4),
                Text('${play.likesCount}'),
              ],
            ),
          ),
          Expanded(
            child: play.tracks.isEmpty
                ? const Center(child: Text('В плейлисте нет треков'))
                : ListView.builder(
                    itemCount: play.tracks.length,
                    itemBuilder: (context, i) {
                      final track = play.tracks[i];
                      return ListTile(
                        leading: const Icon(Icons.audiotrack),
                        title: Text(track.name),
                        subtitle: Text(track.path),
                        onTap: () => _play(ref, play, i),
                      );
                    },
                  ),
          ),
          if (play.tracks.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _play(ref, play, 0),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Слушать'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _play(WidgetRef ref, PlaylistModel play, int index) {
    final resources = PlaylistYandexPath.toDiskResources(play.tracks);
    ref.read(audioPlayerProvider.notifier).playAudiosForYandexDir(
          resources,
          index,
        );
  }
}
