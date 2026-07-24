import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'dart:io';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/downloader_use_case.dart.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path/path.dart' as p;

class DownloadProgress {
  final double progress;
  final bool done;
  DownloadProgress({required this.progress, this.done = false});
}

class MultiDownloadNotifier
    extends StateNotifier<Map<String, DownloadProgress>> {
  Ref ref;
  MultiDownloadNotifier({required this.ref}) : super({});
  DownloaderRepository _repo = DownloaderRepository();
  Future<void> startDownloadYandex(BuildContext ctx, DiskResource file) async {
    String prefix = 'disk:/$baseFolderYandex/';
    String relativePath =
        file.path.startsWith(prefix)
            ? file.path.substring(prefix.length)
            : file.path;
    List<String> parts = p.split(relativePath);
    String fileName = parts.removeLast();
    String folderPath = p.joinAll(parts);
    final localFolderRelativePath = folderPath;
    final dir = Directory(
      await DownloaderUseCase.getDownloadsDir().then(
        (dir) => p.join(dir.path, localFolderRelativePath),
      ),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    log('Saving file to folder: ${dir.path}');
    log('File name: $fileName');

    try {
      state = {...state, file.name: DownloadProgress(progress: 0)};
      await DownloaderUseCase.downloadFileYandexWithProgress(
        ctx,
        file,
        localFolderRelativePath, 
        onProgress: (progress) {
          state = {...state, file.name: DownloadProgress(progress: progress)};
        },
      );
    } catch (e, st) {
      log('Download failed: $e\n$st');
    } finally {
      final newState = Map<String, DownloadProgress>.from(state);
      newState.remove(file.name);
      state = newState;
    }

    await ref.read(localFilesProvider.notifier).init();

    final files = ref.read(localFilesProvider).files;
    log('Local files after download: ${files.map((f) => f.path).join(', ')}');
  }

  Future<void> startDownload(
    String fileName,
    List<int> bytes, {
    String? programTitle,
    String? episodeNumber,
  }) async {
    state = {...state, fileName: DownloadProgress(progress: 0)};
    final path = await _repo.pathForFile(fileName);

    await _repo.saveBytesWithProgress(
      path,
      bytes,
      programTitle: programTitle,
      episodeNumber: episodeNumber,
      onProgress: (progress) {
        state = {...state, fileName: DownloadProgress(progress: progress)};
      },
    );
    final newState = Map<String, DownloadProgress>.from(state);
    newState.remove(fileName);
    state = newState;
    ref.read(localFilesProvider.notifier).init();
  }
}

final downloadProvider =
    StateNotifierProvider<MultiDownloadNotifier, Map<String, DownloadProgress>>(
      (ref) => MultiDownloadNotifier(ref: ref),
    );
