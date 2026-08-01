import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/track_cover_thumb.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_yandex_path.dart';
import 'package:flutter/material.dart';

/// Строка трека в «Моём» плейлисте: локальный файл или ещё не скачанный.
class PlaylistTrackTile extends StatelessWidget {
  const PlaylistTrackTile({
    super.key,
    required this.track,
    required this.index,
    required this.onRemove,
    this.file,
    this.onPlay,
  });

  final TrackInPlaylist track;
  final LocalFileInfo? file;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final diskPath = PlaylistYandexPath.toDiskPath(track);
    if (file != null) {
      return ItemLocalFile(
        file: file!,
        yandexResourcePath: diskPath,
        showAddToPlaylist: false,
        reorderIndex: index,
        deleteConfirmTitle: 'Убрать из плейлиста?',
        deleteConfirmMessage:
            'Трек останется в загрузках, но будет удалён из этого плейлиста.',
        deleteConfirmActionLabel: 'Убрать',
        functionDelete: onRemove,
        playAudioCallback: () => onPlay?.call(),
      );
    }

    return AppListRow(
      title: PathService.nameWithoutExtension(track.name),
      meta: track.getProgrammName(),
      subtitle: 'Не скачан',
      leading: TrackCoverThumb(
        resourcePath: diskPath,
        fileName: track.name,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
              child: Icon(
                Icons.drag_handle_rounded,
                color: AppColors.secondaryText,
                size: 22,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Убрать из плейлиста',
            onPressed: () => _confirmRemove(context),
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.secondaryText,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmRemove(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AppDialogShell(
        title: 'Убрать из плейлиста?',
        content: Text(
          'Трек будет удалён из этого плейлиста.',
          style: AppTypography.bodyRegular,
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onRemove();
            },
            child: Text(
              'Убрать',
              style: AppTypography.bodyRegular.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
