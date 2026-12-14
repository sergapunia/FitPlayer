import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/pages/public_playlist_detail_screen.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/playlist_cover_card.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PublicPlaylistTile extends ConsumerWidget {
  const PublicPlaylistTile({super.key, required this.play});

  final PlaylistModel play;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(uidUserFirebase);
    final isMine = uid != null && play.ownerId == uid;
    final isImporting = ref.watch(
      publicPlaylistsProvider.select((s) => s.importingIds.contains(play.id)),
    );

    void openPlaylist() {
      ref.read(currentPublicPlaylistProvider.notifier).state = play;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const PublicPlaylistDetailScreen(),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PlaylistCoverCard(
        play: play,
        onTap: openPlaylist,
        title: play.name,
        subtitle: play.ownerName ?? 'Пользователь',
        leading: const Icon(Icons.public, color: Colors.white, size: 18),
        actions: [
          if (play.savedByMe && !isMine)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(
                Icons.download_done_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
          if (!isMine)
            PlaylistCoverIconButton(
              tooltip: 'Лайк',
              icon: play.likedByMe ? Icons.favorite : Icons.favorite_border,
              color: play.likedByMe ? const Color(0xFFFF8A80) : Colors.white,
              onPressed: () =>
                  ref.read(publicPlaylistsProvider.notifier).toggleLike(play.id),
            ),
          if (!isMine)
            isImporting
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  )
                : PlaylistCoverIconButton(
                    tooltip: play.savedByMe
                        ? 'Убрать из загрузок'
                        : 'Скачать',
                    icon: play.savedByMe
                        ? Icons.download_done_rounded
                        : Icons.download_rounded,
                    onPressed: () => ref
                        .read(publicPlaylistsProvider.notifier)
                        .toggleSave(play.id),
                  ),
        ],
        footer: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.queue_music, size: 16, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              '${play.tracksCount}',
              style: AppTypography.caption.copyWith(color: Colors.white),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              play.likedByMe && !isMine
                  ? Icons.favorite
                  : Icons.favorite_border,
              size: 16,
              color: play.likedByMe && !isMine
                  ? const Color(0xFFFF8A80)
                  : Colors.white,
            ),
            const SizedBox(width: 4),
            Text(
              '${play.likesCount}',
              style: AppTypography.caption.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
