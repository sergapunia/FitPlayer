import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/course_folder_card.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/local_cover_path_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/program_label_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/pages/pdf_viewer_screen.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/new_folder_badge.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/track_cover_thumb.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/select_playlist_dialog.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

class ItemLocalFile extends ConsumerStatefulWidget {
  const ItemLocalFile({
    super.key,
    required this.file,
    required this.playAudioCallback,
    this.functionDelete,
    this.yandexResourcePath,
    this.fallbackPreview,
    this.showAddToPlaylist = true,
    this.reorderIndex,
    this.deleteConfirmTitle,
    this.deleteConfirmMessage,
    this.deleteConfirmActionLabel,
  });
  final LocalFileInfo file;
  final Function playAudioCallback;
  final Function? functionDelete;
  /// Путь на Я.Диске (`disk:/…`), если известен — для обложки.
  final String? yandexResourcePath;
  final String? fallbackPreview;
  final bool showAddToPlaylist;
  /// Если задан — показывается ручка для ReorderableListView.
  final int? reorderIndex;
  final String? deleteConfirmTitle;
  final String? deleteConfirmMessage;
  final String? deleteConfirmActionLabel;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _ItemLocalFileState();
}

class _ItemLocalFileState extends ConsumerState<ItemLocalFile> {
  TypeFile? typeFile;
  String? _coverResourcePath;

  @override
  void initState() {
    super.initState();
    _resolveCoverPath();
  }

  @override
  void didUpdateWidget(covariant ItemLocalFile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path ||
        oldWidget.yandexResourcePath != widget.yandexResourcePath ||
        oldWidget.fallbackPreview != widget.fallbackPreview) {
      _resolveCoverPath();
    }
  }

  Future<void> _resolveCoverPath() async {
    if (widget.yandexResourcePath != null) {
      if (!mounted) return;
      setState(() => _coverResourcePath = widget.yandexResourcePath);
      return;
    }
    try {
      final baseDirPath =
          await ref.read(localFilesProvider.notifier).getBasePath();
      final yandexPath = const LocalCoverPathService().toDiskPath(
        localPath: widget.file.path,
        downloadsBase: baseDirPath,
      );
      if (yandexPath == null) return;
      if (!mounted) return;
      setState(() => _coverResourcePath = yandexPath);
    } catch (_) {
      // без сети / маппинга — останется fallback-иконка
    }
  }

  void onTap() async {
    switch (typeFile) {
      case null:
        break;
      case TypeFile.audio:
        widget.playAudioCallback();
        break;
      case TypeFile.video:
        ref.read(videoPlayerProvider.notifier).playLocalVideo(widget.file.path);
        toVideoPlayer(context);
        break;
      case TypeFile.pdf:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (context) => PdfViewerScreen(
                  path: widget.file.path,
                  title: widget.file.name,
                ),
          ),
        );
        break;
      case TypeFile.dir:
        final baseDirPath =
            await ref.read(localFilesProvider.notifier).getBasePath();
        final relativePath = p.relative(widget.file.path, from: baseDirPath);
        ref.read(localFilesProvider.notifier).openFolder(relativePath);
        break;
    }
  }

  void delete() {
    if (widget.functionDelete != null) {
      widget.functionDelete!();
    } else {
      if (widget.file.isDerictory) {
        ref.read(localFilesProvider.notifier).getBasePath().then((basePath) {
          final relativeDirPath = p.relative(widget.file.path, from: basePath);
          ref
              .read(localFilesProvider.notifier)
              .deleteDirectory(relativeDirPath);
        });
      } else {
        ref.read(localFilesProvider.notifier).deleteFile(widget.file);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.file.isDerictory) {
      typeFile = TypeFile.dir;
    } else {
      typeFile = ChekTypeFilesService.chekTypeFileFromName(widget.file.name);
    }
    final fallbackIcon = ChekTypeFilesService.getIconFileForType('', typeFile);
    final showCover = typeFile == TypeFile.audio ||
        typeFile == TypeFile.video ||
        typeFile == TypeFile.pdf ||
        (widget.fallbackPreview != null && widget.fallbackPreview!.isNotEmpty);
    final isNewFolder = typeFile == TypeFile.dir &&
        ref
            .watch(localFilesProvider)
            .novelFolderPaths
            .contains(widget.file.path);
    if (typeFile == TypeFile.dir) {
      return WithNewFolderBadge(
        show: isNewFolder,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: 6,
          ),
          child: Stack(
            children: [
              CourseFolderCard(
                folder: DiskResource(
                  name: widget.file.name,
                  path: _coverResourcePath ?? widget.file.path,
                  type: 'dir',
                  size: widget.file.size,
                  modified: widget.file.modified,
                ),
                onTap: onTap,
              ),
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: Material(
                  color: AppColors.ink.withValues(alpha: 0.45),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Удалить',
                    onPressed: _confirmDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return WithNewFolderBadge(
      show: isNewFolder,
      child: AppListRow(
      leading: showCover
          ? TrackCoverThumb(
              resourcePath: _coverResourcePath ?? '',
              fileName: widget.file.name,
              isDirectory: typeFile == TypeFile.dir,
              fallbackIcon: fallbackIcon,
              fallbackPreview: widget.fallbackPreview,
              localFilePath: typeFile == TypeFile.audio ? widget.file.path : null,
            )
          : Icon(fallbackIcon, color: AppColors.ink, size: 22),
      title: PathService.nameWithoutExtension(widget.file.name),
      meta: typeFile == TypeFile.dir
          ? null
          : ProgramLabelService.fromPath(
              widget.yandexResourcePath ?? widget.file.path,
            ),
      subtitle: typeFile == TypeFile.dir ? null : 'Скачано',
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.reorderIndex != null)
            ReorderableDragStartListener(
              index: widget.reorderIndex!,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                child: Icon(
                  Icons.drag_handle_rounded,
                  color: AppColors.secondaryText,
                  size: 22,
                ),
              ),
            ),
          if (widget.showAddToPlaylist && typeFile == TypeFile.audio)
            IconButton(
              tooltip: 'В плейлист',
              onPressed: _openAddToPlaylist,
              icon: Icon(
                Icons.playlist_add_rounded,
                color: AppColors.secondaryText,
                size: 20,
              ),
            ),
          IconButton(
            onPressed: _confirmDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.secondaryText,
              size: 20,
            ),
          ),
        ],
      ),
    ),
    );
  }

  Future<TrackInPlaylist> _toTrackInPlaylist() async {
    if (widget.yandexResourcePath != null) {
      return TrackInPlaylist(
        name: widget.file.name,
        path: PathService.extractRelativeFolderPath(widget.yandexResourcePath!),
      );
    }
    final baseDirPath =
        await ref.read(localFilesProvider.notifier).getBasePath();
    final relative = p.relative(widget.file.path, from: baseDirPath);
    var folder = p.dirname(relative).replaceAll('\\', '/');
    if (folder == '.') folder = '';
    return TrackInPlaylist(name: widget.file.name, path: folder);
  }

  Future<void> _openAddToPlaylist() async {
    final track = await _toTrackInPlaylist();
    if (!mounted) return;
    DialogService.showMyDialog(
      context,
      (_) => SelectPlaylistDialog.forLocalTrack(track: track),
    );
  }

  void _confirmDelete() {
    final title = widget.deleteConfirmTitle ?? 'Удалить?';
    final message = widget.deleteConfirmMessage ??
        'Вы уверены, что хотите удалить файл/папку?';
    final actionLabel = widget.deleteConfirmActionLabel ?? 'Удалить';
    showDialog(
      context: context,
      builder: (context) => AppDialogShell(
        title: title,
        content: Text(
          message,
          style: AppTypography.bodyRegular,
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              delete();
            },
            child: Text(
              actionLabel,
              style: AppTypography.bodyRegular.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
