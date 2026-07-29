import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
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
    final uid = ref.watch(uidUserFirebase);
    final isMine = uid != null && play.ownerId == uid;

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: () {
        ref.read(currentPublicPlaylistProvider.notifier).state = play;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const PublicPlaylistDetailScreen(),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.public, size: 20, color: AppColors.secondaryText),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(play.name, style: AppTypography.h2),
              ),
              if (play.savedByMe && !isMine)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xxs),
                  child: Icon(
                    Icons.bookmark,
                    size: 18,
                    color: AppColors.ink,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            play.ownerName ?? 'Пользователь',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(Icons.queue_music, size: 18, color: AppColors.secondaryText),
              const SizedBox(width: AppSpacing.xxs),
              Text('${play.tracksCount}', style: AppTypography.caption),
              const SizedBox(width: AppSpacing.md),
              Icon(
                play.likedByMe && !isMine
                    ? Icons.favorite
                    : Icons.favorite_border,
                size: 18,
                color: play.likedByMe && !isMine
                    ? AppColors.danger
                    : AppColors.secondaryText,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text('${play.likesCount}', style: AppTypography.caption),
              const Spacer(),
              if (!isMine)
                IconButton(
                  tooltip: 'Лайк',
                  onPressed: () => ref
                      .read(publicPlaylistsProvider.notifier)
                      .toggleLike(play.id),
                  icon: Icon(
                    play.likedByMe ? Icons.favorite : Icons.favorite_border,
                    color: play.likedByMe
                        ? AppColors.danger
                        : AppColors.secondaryText,
                  ),
                ),
              if (!isMine)
                IconButton(
                  tooltip: play.savedByMe ? 'Убрать закладку' : 'В закладки',
                  onPressed: () => ref
                      .read(publicPlaylistsProvider.notifier)
                      .toggleSave(play.id),
                  icon: Icon(
                    play.savedByMe ? Icons.bookmark : Icons.bookmark_border,
                    color:
                        play.savedByMe ? AppColors.ink : AppColors.secondaryText,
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
                icon: Icon(Icons.share, color: AppColors.secondaryText),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
