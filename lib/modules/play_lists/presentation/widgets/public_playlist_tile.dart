import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/pages/public_playlist_detail_screen.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

class PublicPlaylistTile extends ConsumerWidget {
  const PublicPlaylistTile({super.key, required this.play});

  final PlaylistModel play;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          ref.read(currentPublicPlaylistProvider.notifier).state = play;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PublicPlaylistDetailScreen(),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.grey.withAlpha(50),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.public, size: 20, color: Colors.blueGrey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      play.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                play.ownerName ?? 'Пользователь',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.queue_music, size: 18),
                  const SizedBox(width: 4),
                  Text('${play.tracksCount}'),
                  const SizedBox(width: 16),
                  Icon(
                    play.likedByMe ? Icons.favorite : Icons.favorite_border,
                    size: 18,
                    color: play.likedByMe ? Colors.red : null,
                  ),
                  const SizedBox(width: 4),
                  Text('${play.likesCount}'),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Лайк',
                    onPressed: () => ref
                        .read(publicPlaylistsProvider.notifier)
                        .toggleLike(play.id),
                    icon: Icon(
                      play.likedByMe ? Icons.favorite : Icons.favorite_border,
                      color: play.likedByMe ? Colors.red : null,
                    ),
                  ),
                  IconButton(
                    tooltip: play.savedByMe ? 'Убрать закладку' : 'В закладки',
                    onPressed: () => ref
                        .read(publicPlaylistsProvider.notifier)
                        .toggleSave(play.id),
                    icon: Icon(
                      play.savedByMe
                          ? Icons.bookmark
                          : Icons.bookmark_border,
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
                              '${play.ownerName != null ? ' от ${play.ownerName}' : ''}'
                              ' (${play.tracksCount} треков, ❤ ${play.likesCount})',
                        ),
                      );
                    },
                    icon: const Icon(Icons.share),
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
