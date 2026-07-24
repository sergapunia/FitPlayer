import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/pages/pdf_viewer_screen.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/pages/video_player_screen.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import "package:http/http.dart" as http;
import 'package:permission_handler/permission_handler.dart';

class DownloaderUseCase {
  static DownloaderRepository _repo = DownloaderRepository();
  static Future<Directory> getDownloadsDir([String? subDir])async{
    return  await _repo.downloadsDir(subDir);
  }
  static Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) {
      // iOS обычно не требует storage permission для записи app-содержимого
      return true;
    }

    final deviceInfo = await DeviceInfoPlugin().androidInfo;
    final sdkInt = deviceInfo.version.sdkInt;
    if (sdkInt >= 33) {
      // Android 13+
      final imageStatus = await Permission.photos.request();
      final videoStatus = await Permission.videos.request();
      final audioStatus = await Permission.audio.request();
      return imageStatus.isGranted &&
          videoStatus.isGranted &&
          audioStatus.isGranted;
    } else if (sdkInt >= 30) {
      // Android 11 и 12
      final status = await Permission.manageExternalStorage.request();
      return status.isGranted;
    } else {
      // Android 10 и ниже
      final status = await Permission.storage.request();
      return status.isGranted;
    }
  }

  static Future<void> openFile(LocalFileInfo f) async {
    await _repo.open(f);
  }

  static Future<void> deleteFile(LocalFileInfo f) async {
    await _repo.delete(f);
  }

  static Future<List<LocalFileInfo>> getListFiles() async {
    return await _repo.list();
  }

  static Future<void> openLocalFile(
    BuildContext context,
    LocalFileInfo f,
  ) async {
    if (context.mounted) {
      final lower = f.name.toLowerCase();
      TypeFile? type = ChekTypeFilesService.chekTypeFileFromName(lower);
      switch (type) {
        case null:
          await DownloaderUseCase.openFile(f);
          return;
        case TypeFile.audio:
          // Navigator.of(context).push(
          //   MaterialPageRoute(
          //     builder: (_) => AudioPlayerScreen(path: f.path, title: f.name),
          //   ),
          // );
          // await ProviderScope.containerOf(
          //   context,
          // ).read(audioPlayerProvider.notifier).playLocalFile(f.path, f.name);
          break;
        case TypeFile.video:
          // Navigator.of(context).push(
          //   MaterialPageRoute(
          //     builder: (_) => VideoPlayerScreen(path: f.path, title: f.name),
          //   ),
          // );
          break;
        case TypeFile.pdf:
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PdfViewerScreen(path: f.path, title: f.name),
            ),
          );
          break;
        case TypeFile.dir:
      }
    }
  }

  static Future<void> deleteLocalFile(
    BuildContext context,
    LocalFileInfo f,
    Function callbackRefresh,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Удалить файл?'),
            content: Text('Вы уверены, что хотите удалить "${f.name}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Отмена'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(
                  'Удалить',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      await deleteFile(f);
      if (!context.mounted) return;
      await callbackRefresh();
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Удалено: ${f.name}')));
    }
  }

  static Future<File?> downloadFileYandexWithProgress(
    BuildContext context,
    DiskResource file,
    String pathSaveLocal, {
    required ProgressCallback onProgress,
  }) async {
    try {
      if (await requestStoragePermission() == true) {
        log("Start download file from yandex ${file.path}");
        final url = await YandexDiskAPI.shared.getDownloadUrl(path: file.path);
        final request = http.Request('GET', url);
        final response = await http.Client().send(request);
        if (response.statusCode < 200 || response.statusCode > 299) {
          throw Exception('Download failed: ${response.statusCode}');
        }
        final contentLength = response.contentLength ?? 1;
        final buffer = <int>[];
        int received = 0;

        await for (var chunk in response.stream) {
          buffer.addAll(chunk);
          received += chunk.length;
          onProgress(received / contentLength * 0.9);
        }

        String? programTitle;
        String? episodeNumber;
        final name = file.name;
        final epRegex = RegExp(r'(?:Выпуск\\s+|#)(\\d+)');
        final epMatch = epRegex.firstMatch(name);
        if (epMatch != null) episodeNumber = epMatch.group(1);
        final progRegex = RegExp(r'^([^\\-]+)\\s*-');
        final progMatch = progRegex.firstMatch(name);
        if (progMatch != null) programTitle = progMatch.group(1)?.trim();
        final path = await DownloaderRepository().pathForFile(
          file.name,
          pathSaveLocal,
        );
        final local = await DownloaderRepository().saveBytesWithProgress(
          path,
          buffer,
          programTitle: programTitle,
          episodeNumber: episodeNumber,
          onProgress: (saveProg) => onProgress(0.9 + saveProg * 0.1),
        );
        log("File yandex download success!");
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Файл ${file.name} скачан!')));
        }
        return local;
      } else {
        log("Not permission storage!");
        return null;
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ошибка скачивания: $e')));
      }
      log("Error download file $e");
      return null;
    }
  }
}



  // Future<void> _downloadAndOpenAudioWithPlaylist(DiskResource file) async {
  //   try {
  //     setState(() {
  //       _loading = true;
  //     });

  //     // Получаем все аудиофайлы в текущей папке
  //     final audioFiles = _files.where((f) => _isAudioFile(f.name)).toList();
  //     final currentIndex = audioFiles.indexWhere((f) => f.path == file.path);

  //     if (currentIndex == -1) {
  //       throw Exception('Файл не найден в списке');
  //     }

  //     // Скачиваем все треки плейлиста
  //     final List<String> localPaths = [];

  //     for (final track in audioFiles) {
  //       final url = await YandexDiskAPI.shared.getDownloadUrl(path: track.path);
  //       final resp = await http.get(url);

  //       if (resp.statusCode == 200) {
  //         final localFile = await DownloadsService.instance.saveBytesWithMeta(
  //           track.name,
  //           resp.bodyBytes,
  //           programTitle: null,
  //           episodeNumber: null,
  //         );
  //         localPaths.add(localFile.path);
  //       } else {
  //         throw Exception('Ошибка загрузки файла: ${track.name}');
  //       }
  //     }

  //     if (!mounted) return;

  //     // Открываем плеер с локальным плейлистом
  //     Navigator.of(context).push(
  //       MaterialPageRoute(
  //         builder:
  //             (_) => AudioPlayerScreen(
  //               path: localPaths[currentIndex],
  //               title: file.name,
  //               isNetwork: false,
  //               audioFiles: audioFiles,
  //               localPaths: localPaths,
  //               currentIndex: currentIndex,
  //               currentPath: _currentPath,
  //             ),
  //       ),
  //     );
  //   } catch (e) {
  //     if (!mounted) return;
  //     ScaffoldMessenger.of(
  //       context,
  //     ).showSnackBar(SnackBar(content: Text('Ошибка создания плейлиста: $e')));
  //   } finally {
  //     if (mounted) {
  //       setState(() {
  //         _loading = false;
  //       });
  //     }
  //   }
  // }
