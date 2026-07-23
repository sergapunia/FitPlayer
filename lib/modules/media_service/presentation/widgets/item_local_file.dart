import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/pages/pdf_viewer_screen.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/pages/video_player_screen.dart';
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
  });
  final LocalFileInfo file;
  final Function playAudioCallback;
  final Function? functionDelete;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _ItemLocalFileState();
}

class _ItemLocalFileState extends ConsumerState<ItemLocalFile> {
  TypeFile? typeFile;
  @override
  void initState() {
    super.initState();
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
    return InkWell(
      onTap: () {
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        child: Container(
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green.withAlpha(25), // Colors.grey.withAlpha(25),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              iconItem(),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  PathService.nameWithoutExtension(widget.file.name),
                  style: const TextStyle(color: Colors.black),
                ),
              ),
              playIcon(),
              deleteIcon(),
            ],
          ),
        ),
      ),
    );
  }

  Widget deleteIcon() {
    return IconButton(
      onPressed: () {
        showDialog(
          context: context,
          builder:
              (context) => AlertDialog(
                content: Text("Вы уверены что хотите удалить файл/папку ?"),
                actions: [
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    child: Row(children: [Text("Отмена"), Icon(Icons.close)]),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      delete();
                      Navigator.pop(context);
                    },
                    child: Row(
                      children: [
                        Text("Удалить"),
                        Icon(
                          Icons.delete_outline,
                          color: Colors.red.withAlpha(200),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        );
      },
      icon: Icon(
        Icons.delete_outline,
        color: Colors.red.withAlpha(200),
        size: 20,
      ),
    );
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
