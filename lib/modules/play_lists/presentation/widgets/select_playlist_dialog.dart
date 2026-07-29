import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/download_yandex_result.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/downloads_state.dart';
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
  List<String> selectedIds = [];
  bool _busy = false;

  Future<void> _downloadAndAdd() async {
    if (_busy) return;
    setState(() => _busy = true);

    final messenger = ScaffoldMessenger.of(context);
    final fileName = widget.resourse.name;

    try {
      final result = await ref
          .read(downloadProvider.notifier)
          .startDownloadYandex(widget.resourse);

      if (result.outcome == DownloadYandexOutcome.success) {
        await ref
            .read(playlistProvider.notifier)
            .addDownloadedTrackToPlaylists(selectedIds, widget.resourse);
        messenger.showSnackBar(
          SnackBar(content: Text('Файл $fileName скачан!')),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              result.message ?? 'Не удалось скачать файл $fileName',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(playlistProvider);
    List<PlaylistModel> currentPlays = ref
        .read(playlistProvider.notifier)
        .getPlaylistsValidateForTrack(
          TrackInPlaylist(
            name: widget.resourse.name,
            path: PathService.extractRelativeFolderPath(widget.resourse.path),
          ),
        );
    return AppDialogShell(
      title: 'Добавить трек в плейлист?',
      content: currentPlays.isEmpty
          ? emptyBody()
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: currentPlays.map((e) => playlistItem(e)).toList(),
              ),
            ),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: _busy ? null : () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Скачать',
          icon: Icons.download,
          expanded: false,
          isLoading: _busy,
          onPressed: _busy ? null : _downloadAndAdd,
        ),
      ],
    );
  }

  Widget emptyBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Нет доступных плейлистов.',
          style: AppTypography.caption,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppPrimaryButton(
          label: 'Создать плейлист',
          icon: Icons.add,
          expanded: false,
          onPressed: () {
            DialogService.showMyDialog(
              context,
              (dContext) => DialogAddPlaylist(),
            );
          },
        ),
      ],
    );
  }

  Widget playlistItem(PlaylistModel play) {
    bool selected = selectedIds.contains(play.id);
    return AppCard(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      elevated: false,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Checkbox(
            value: selected,
            onChanged: _busy
                ? null
                : (v) {
                    if (mounted) {
                      setState(() {
                        selected
                            ? selectedIds.remove(play.id)
                            : selectedIds.add(play.id);
                      });
                    }
                  },
          ),
          Expanded(child: Text(play.name, style: AppTypography.body)),
        ],
      ),
    );
  }
}
