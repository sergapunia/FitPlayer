import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/riverpod/is_active_downloading.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/pages/yandex_pdf_viewer.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/downloads_state.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/select_playlist_dialog.dart';
import 'package:fitplayer_flutter/modules/video_player/riverpod/video_player_controller.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    //   if (file.type == 'dir') {
    //   _openFolder(file);
    // } else if (_isAudioFile(file.name)) {
    //   _downloadAndOpenAudioWithPlaylist(file);
    // } else {
    //   _downloadAndOpen(file);
    // }
  }

  Future<void> download() async {
    // await DownloaderUseCase.downloadFileYandex(context, widget.item);
    await ref
        .read(downloadProvider.notifier)
        .startDownloadYandex(context, widget.item);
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
    chekIsLocal();
    super.initState();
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
    bool isDownloading = ref.watch(isDownloadingProvider);
    return localFileInfo != null && typeFile != TypeFile.dir
        ? ItemLocalFile(
          file: localFileInfo!,
          playAudioCallback: () {
            widget.playAudios(widget.index);
          },
        )
        : InkWell(
          onTap: () {
            _onItemTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    typeFile == TypeFile.dir && localFileInfo != null
                        ? Colors.green.withAlpha(25)
                        : Colors.grey.withAlpha(25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  iconItem(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      PathService.nameWithoutExtension(widget.item.name),
                      style: const TextStyle(color: Colors.black),
                    ),
                  ),
                  playIcon(),
                  if (isDownloading) downloadButton(),
                ],
              ),
            ),
          ),
        );
  }

  Widget downloadButton() {
    if (typeFile != TypeFile.dir && localFileInfo == null) {
      return IconButton(
        icon: const Icon(Icons.download_for_offline),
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
    return SizedBox.shrink();
  }

  Widget playIcon() {
    if (typeFile == TypeFile.audio || typeFile == TypeFile.video) {
      return const Icon(Icons.play_arrow, color: Colors.green);
    } else {
      return SizedBox.shrink();
    }
  }

  Widget iconItem() {
    IconData icon = ChekTypeFilesService.getIconFileForType("", typeFile);
    Color color = ChekTypeFilesService.getColorFileForType("", typeFile);
    return Icon(icon, color: color);
  }
}
