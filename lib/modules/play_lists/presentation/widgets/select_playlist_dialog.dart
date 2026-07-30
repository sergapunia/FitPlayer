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
  /// Скачать с Диска и добавить в выбранные плейлисты.
  const SelectPlaylistDialog({super.key, required this.resourse}) : track = null;

  /// Уже скачанный трек — только членство в плейлистах.
  const SelectPlaylistDialog.forLocalTrack({
    super.key,
    required this.track,
  }) : resourse = null;

  final DiskResource? resourse;
  final TrackInPlaylist? track;

  bool get alreadyDownloaded => track != null;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _SelectPlaylistDialogState();
}

class _SelectPlaylistDialogState extends ConsumerState<SelectPlaylistDialog> {
  List<String> selectedIds = [];
  bool _busy = false;
  bool _selectionReady = false;

  TrackInPlaylist get _track =>
      widget.track ??
      TrackInPlaylist(
        name: widget.resourse!.name,
        path: PathService.extractRelativeFolderPath(widget.resourse!.path),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        selectedIds = ref
            .read(playlistProvider.notifier)
            .playlistIdsContainingTrack(_track);
        _selectionReady = true;
      });
    });
  }

  void _downloadAndAdd() {
    if (_busy || widget.resourse == null) return;

    final ids = List<String>.from(selectedIds);
    final resource = widget.resourse!;
    final track = _track;
    final fileName = resource.name;
    final downloadNotifier = ref.read(downloadProvider.notifier);
    final playlistNotifier = ref.read(playlistProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    Navigator.pop(context);

    // Скачивание в фоне — прогресс сверху, как у видео.
    Future<void>(() async {
      final result = await downloadNotifier.startDownloadYandex(resource);
      if (result.outcome == DownloadYandexOutcome.success) {
        await playlistNotifier.syncTrackInPlaylists(track, ids);
        messenger.showSnackBar(
          SnackBar(content: Text('Файл $fileName скачан!')),
        );
      } else if (result.outcome != DownloadYandexOutcome.cancelled) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              result.message ?? 'Не удалось скачать файл $fileName',
            ),
          ),
        );
      }
    });
  }

  Future<void> _saveMembership() async {
    if (_busy) return;
    setState(() => _busy = true);

    final playlistNotifier = ref.read(playlistProvider.notifier);
    final ids = List<String>.from(selectedIds);
    final track = _track;
    try {
      Navigator.pop(context);
      await playlistNotifier.syncTrackInPlaylists(track, ids);
    } catch (_) {
      // уже закрыли диалог
    }
  }

  Future<void> _createPlaylist() async {
    final newId = await DialogService.showMyDialog<String>(
      context,
      (_) => const DialogAddPlaylist(),
    );
    if (!mounted || newId == null) return;
    setState(() {
      if (!selectedIds.contains(newId)) {
        selectedIds = [...selectedIds, newId];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(playlistProvider);
    final currentPlays = ref
        .read(playlistProvider.notifier)
        .getPlaylistsValidateForTrack(_track);

    return AppDialogShell(
      title: 'Добавить трек в плейлист?',
      content: currentPlays.isEmpty
          ? emptyBody()
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...currentPlays.map((e) => playlistItem(e)),
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _createPlaylist,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Создать плейлист'),
                    ),
                  ),
                ],
              ),
            ),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: _busy ? null : () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: widget.alreadyDownloaded ? 'Сохранить' : 'Скачать',
          icon: widget.alreadyDownloaded ? Icons.check : Icons.download,
          expanded: false,
          isLoading: widget.alreadyDownloaded
              ? (_busy || !_selectionReady)
              : !_selectionReady,
          onPressed: (!_selectionReady || _busy)
              ? null
              : (widget.alreadyDownloaded ? _saveMembership : _downloadAndAdd),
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
        const SizedBox(height: AppSpacing.md),
        AppPrimaryButton(
          label: 'Создать плейлист',
          icon: Icons.add,
          expanded: true,
          onPressed: _createPlaylist,
        ),
      ],
    );
  }

  Widget playlistItem(PlaylistModel play) {
    final selected = selectedIds.contains(play.id);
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
