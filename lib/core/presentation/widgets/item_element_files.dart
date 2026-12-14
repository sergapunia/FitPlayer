import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/riverpod/is_active_downloading.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/download_yandex_result.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/program_label_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/pages/yandex_pdf_viewer.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/new_folder_badge.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/track_cover_thumb.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/downloads_state.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/select_playlist_dialog.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/presentation/widgets/cloud_source_indicator.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/course_folder_card.dart';

class ItemElementFiles extends ConsumerStatefulWidget {
  const ItemElementFiles({
    super.key,
    required this.item,
    required this.playAudios,
    required this.index,
  });
  final DiskResource item;
  final int index;
  final Function(int) playAudios;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ItemElementFilesState();
}

class _ItemElementFilesState extends ConsumerState<ItemElementFiles> {
  TypeFile? typeFile;
  static const bool _enableFolderCards = true;
  Future<void> _onItemTap() async {
    switch (typeFile) {
      case null:
        break;
      case TypeFile.audio:
        widget.playAudios(widget.index);
        break;
      case TypeFile.video:
        ref
            .read(videoPlayerProvider.notifier)
            .playVideoYandex(widget.item.path);
        toVideoPlayer(context);
        break;
      case TypeFile.pdf:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => YandexPdfViewer(path: widget.item.path),
          ),
        );
        break;
      case TypeFile.dir:
        ref.read(yandexDiscState.notifier).openFolder(widget.item);
        break;
    }
  }

  Future<void> download() async {
    final result = await ref
        .read(downloadProvider.notifier)
        .startDownloadYandex(widget.item);
    if (!mounted) return;
    if (result.outcome == DownloadYandexOutcome.success) {
      AppSnack.show(context, 'Файл ${widget.item.name} скачан!');
    } else if (result.outcome == DownloadYandexOutcome.cancelled) {
      AppSnack.show(context, 'Загрузка отменена');
    } else if (result.message != null) {
      AppSnack.show(context, result.message!);
    }
  }

  LocalFileInfo? localFileInfo;
  Future<void> chekIsLocal() async {
    if (widget.item.type == 'dir') {
      typeFile = TypeFile.dir;
    }
    localFileInfo = await ref
        .read(localFilesProvider.notifier)
        .getLocalFileInfoIfExists(widget.item.path, typeFile == TypeFile.dir);
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    chekIsLocal();
  }

  @override
  void didUpdateWidget(covariant ItemElementFiles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.path != widget.item.path) {
      localFileInfo = null;
      chekIsLocal();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(localFilesProvider, (old, newData) {
      chekIsLocal();
    });
    if (widget.item.type == 'dir') {
      typeFile = TypeFile.dir;
    } else {
      typeFile = ChekTypeFilesService.chekTypeFileFromName(widget.item.name);
    }
    final isDownloadingMode = ref.watch(isDownloadingProvider);
    final downloads = ref.watch(downloadProvider);
    final activeDownload = downloads[widget.item.path];
    final isThisDownloading = activeDownload != null;

    if (isThisDownloading) {
      return _downloadingRow(activeDownload);
    }

    if (localFileInfo != null && typeFile != TypeFile.dir) {
      return ItemLocalFile(
        file: localFileInfo!,
        yandexResourcePath: widget.item.path,
        // Аудио — только ID3, без preview видео.
        fallbackPreview:
            typeFile == TypeFile.audio ? null : widget.item.preview,
        playAudioCallback: () {
          widget.playAudios(widget.index);
        },
      );
    }

    final indexLabel = (widget.index + 1).toString().padLeft(2, '0');
    final fallbackIcon = ChekTypeFilesService.getIconFileForType('', typeFile);
    final isAudio = typeFile == TypeFile.audio;
    final isMusicFolder = typeFile == TypeFile.dir &&
        CoverArtCache.isMusicFolderName(widget.item.name);
    final showCover = isAudio ||
        isMusicFolder ||
        typeFile == TypeFile.video ||
        typeFile == TypeFile.pdf ||
        (widget.item.preview != null && widget.item.preview!.isNotEmpty);

    final programLabel = ProgramLabelService.fromPath(widget.item.path);
    final discState = ref.watch(yandexDiscState);
    final isNewFolder = typeFile == TypeFile.dir &&
        discState.novelFolderPaths.contains(widget.item.path);

    if (typeFile == TypeFile.dir && _enableFolderCards) {
      return WithNewFolderBadge(
        show: isNewFolder,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: 6,
          ),
          child: CourseFolderCard(
            folder: widget.item,
            reloadToken: discState.coverEpoch,
            onTap: () => ref.read(yandexDiscState.notifier).openFolder(
                  widget.item,
                ),
          ),
        ),
      );
    }

    return WithNewFolderBadge(
      show: isNewFolder,
      child: AppListRow(
        indexLabel: typeFile == TypeFile.dir ? null : indexLabel,
        leading: showCover
            ? TrackCoverThumb(
                resourcePath: widget.item.path,
                fileName: widget.item.name,
                isDirectory: typeFile == TypeFile.dir,
                fallbackIcon: fallbackIcon,
                fallbackPreview:
                    (isAudio || isMusicFolder) ? null : widget.item.preview,
                reloadToken: discState.coverEpoch,
              )
            : Icon(
                fallbackIcon,
                color: AppColors.ink,
                size: 22,
              ),
        title: PathService.nameWithoutExtension(widget.item.name),
        meta: typeFile == TypeFile.dir ? null : programLabel,
        subtitle: typeFile == TypeFile.dir
            ? null
            : typeFile == TypeFile.audio
                ? 'Аудио'
                : typeFile == TypeFile.video
                    ? 'Видео'
                    : typeFile == TypeFile.pdf
                        ? 'PDF'
                        : null,
        onTap: _onItemTap,
        trailing: _trailing(isDownloadingMode),
        onTrailingTap: null,
      ),
    );
  }

  Widget _trailing(bool isDownloadingMode) {
    final download = isDownloadingMode ? downloadButton() : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _adminCloudDot(),
        if (typeFile == TypeFile.audio) _playlistAddButton(),
        if (download != null) download,
      ],
    );
  }

  Widget _adminCloudDot() {
    if (!ref.watch(premiumProvider).isAdmin) {
      return const SizedBox.shrink();
    }
    return ValueListenableBuilder<CloudProviderType>(
      valueListenable: CloudStorageRepository.shared.activeProviderNotifier,
      builder: (_, provider, __) => Padding(
        padding: const EdgeInsets.only(right: 4),
        child: CloudSourceDot(provider: provider),
      ),
    );
  }

  Widget _playlistAddButton() {
    return IconButton(
      tooltip: 'В плейлист',
      onPressed: () {
        DialogService.showMyDialog(
          context,
          (dContext) => SelectPlaylistDialog(resourse: widget.item),
        );
      },
      icon: Icon(
        Icons.playlist_add_rounded,
        color: AppColors.secondaryText,
        size: 22,
      ),
    );
  }

  Widget _downloadingRow(DownloadProgress progress) {
    final indexLabel = (widget.index + 1).toString().padLeft(2, '0');
    final fallbackIcon = ChekTypeFilesService.getIconFileForType('', typeFile);
    final percent = (progress.progress * 100).toStringAsFixed(0);
    return AppListRow(
      indexLabel: typeFile == TypeFile.dir ? null : indexLabel,
      leading: TrackCoverThumb(
        resourcePath: widget.item.path,
        fileName: widget.item.name,
        isDirectory: false,
        fallbackIcon: fallbackIcon,
        fallbackPreview:
            typeFile == TypeFile.audio ? null : widget.item.preview,
      ),
      title: PathService.nameWithoutExtension(widget.item.name),
      meta: ProgramLabelService.fromPath(widget.item.path),
      subtitle: 'Скачивается · $percent%',
      onTap: null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _adminCloudDot(),
          IconButton(
            tooltip: 'Отменить',
            onPressed: () => ref
                .read(downloadProvider.notifier)
                .cancelDownload(widget.item.path),
            icon: Icon(
              Icons.close_rounded,
              color: AppColors.danger,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget downloadButton() {
    if (typeFile != TypeFile.dir && localFileInfo == null) {
      return IconButton(
        icon: Icon(Icons.download_outlined, color: AppColors.secondaryText),
        onPressed: () {
          if (typeFile == TypeFile.audio) {
            DialogService.showMyDialog(
              context,
              (dContext) => SelectPlaylistDialog(resourse: widget.item),
            );
          } else {
            download();
          }
        },
      );
    }
    return const SizedBox.shrink();
  }
}
