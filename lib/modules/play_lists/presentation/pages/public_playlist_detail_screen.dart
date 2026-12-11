import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/track_cover_thumb.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_yandex_path.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PublicPlaylistDetailScreen extends ConsumerWidget {
  const PublicPlaylistDetailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final play = ref.watch(currentPublicPlaylistProvider);
    if (play == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: const AppEmptyState(message: 'Плейлист не выбран'),
      );
    }

    final uid = ref.watch(uidUserFirebase);
    final isMine = uid != null && play.ownerId == uid;
    final isImporting = ref.watch(
      publicPlaylistsProvider.select((s) => s.importingIds.contains(play.id)),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(play.name),
        actions: [
          if (!isMine)
            IconButton(
              tooltip: 'Лайк',
              onPressed: () =>
                  ref.read(publicPlaylistsProvider.notifier).toggleLike(play.id),
              icon: Icon(
                play.likedByMe ? Icons.favorite : Icons.favorite_border,
                color: play.likedByMe ? AppColors.danger : AppColors.ink,
              ),
            ),
          if (!isMine)
            IconButton(
              tooltip: isImporting
                  ? 'Скачивание…'
                  : play.savedByMe
                      ? 'Убрать из загрузок'
                      : 'Скачать',
              onPressed: isImporting
                  ? null
                  : () => ref
                      .read(publicPlaylistsProvider.notifier)
                      .toggleSave(play.id),
              icon: isImporting
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.ink,
                      ),
                    )
                  : Icon(
                      play.savedByMe
                          ? Icons.download_done_rounded
                          : Icons.download_rounded,
                      color: play.savedByMe
                          ? AppColors.ink
                          : AppColors.secondaryText,
                    ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.xs,
              AppSpacing.page,
              AppSpacing.xxs,
            ),
            child: Row(
              children: [
                Icon(Icons.public, size: 18, color: AppColors.secondaryText),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    play.ownerName ?? 'Пользователь',
                    style: AppTypography.caption,
                  ),
                ),
                Icon(
                  play.likedByMe && !isMine
                      ? Icons.favorite
                      : Icons.favorite_border,
                  size: 16,
                  color: play.likedByMe && !isMine
                      ? AppColors.danger
                      : AppColors.secondaryText,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text('${play.likesCount}', style: AppTypography.caption),
              ],
            ),
          ),
          Expanded(
            child: play.tracks.isEmpty
                ? const AppEmptyState(message: 'В плейлисте нет треков')
                : ListView.builder(
                    itemCount: play.tracks.length,
                    itemBuilder: (context, i) {
                      final track = play.tracks[i];
                      final diskPath = PlaylistYandexPath.toDiskPath(track);
                      return AppListRow(
                        title: track.name,
                        subtitle: track.path,
                        indexLabel: '${i + 1}',
                        leading: TrackCoverThumb(
                          resourcePath: diskPath,
                          fileName: track.name,
                        ),
                        onTap: () => _play(context, ref, play, i),
                      );
                    },
                  ),
          ),
          if (play.tracks.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: AppPrimaryButton(
                  label: 'Слушать',
                  icon: Icons.play_arrow,
                  onPressed: () => _play(context, ref, play, 0),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _play(
    BuildContext context,
    WidgetRef ref,
    PlaylistModel play,
    int index,
  ) {
    if (index < 0 || index >= play.tracks.length) return;
    final track = play.tracks[index];
    if (ChekTypeFilesService.chekTypeFileFromName(track.name) ==
        TypeFile.video) {
      ref
          .read(videoPlayerProvider.notifier)
          .playVideoYandex(PlaylistYandexPath.toDiskPath(track));
      toVideoPlayer(context);
      return;
    }
    final resources = PlaylistYandexPath.toDiskResources(play.tracks);
    ref.read(audioPlayerProvider.notifier).playAudiosForYandexDir(
          resources,
          index,
        );
  }
}
