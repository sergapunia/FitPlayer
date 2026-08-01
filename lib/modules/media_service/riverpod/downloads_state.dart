import 'dart:io';

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/download_yandex_result.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/yandex_path_mapper.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/downloader_use_case.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

class DownloadProgress {
  final double progress;
  final bool done;
  final String displayName;
  final String yandexPath;

  DownloadProgress({
    required this.progress,
    required this.displayName,
    required this.yandexPath,
    this.done = false,
  });

  DownloadProgress copyWith({double? progress, bool? done}) {
    return DownloadProgress(
      progress: progress ?? this.progress,
      displayName: displayName,
      yandexPath: yandexPath,
      done: done ?? this.done,
    );
  }
}

class MultiDownloadNotifier
    extends StateNotifier<Map<String, DownloadProgress>> {
  Ref ref;
  MultiDownloadNotifier({required this.ref}) : super({});
  final DownloaderRepository _repo = DownloaderRepository();
  final YandexPathMapper _pathMapper = const YandexPathMapper();
  final Map<String, http.Client> _clients = {};
  final Set<String> _cancelled = {};
  final Map<String, Future<DownloadYandexResult>> _inFlight = {};

  /// Ключ — путь на Я.Диске. Повторный вызов ждёт тот же Future.
  Future<DownloadYandexResult> startDownloadYandex(
    DiskResource file, {
    bool refreshLocalList = true,
  }) async {
    final key = file.path;
    final existing = _inFlight[key];
    if (existing != null) {
      return existing;
    }

    final future = _runDownloadYandex(
      file,
      refreshLocalList: refreshLocalList,
    );
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<DownloadYandexResult> _runDownloadYandex(
    DiskResource file, {
    required bool refreshLocalList,
  }) async {
    final key = file.path;

    final split = _pathMapper.splitFilePath(file.path);
    final localFolderRelativePath = split.folderRelative;
    final dir = Directory(
      await DownloaderUseCase.getDownloadsDir().then(
        (dir) => p.join(dir.path, localFolderRelativePath),
      ),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    log('Saving file to folder: ${dir.path}');
    log('File name: ${split.fileName}');

    final client = http.Client();
    _clients[key] = client;
    _cancelled.remove(key);

    DownloadYandexResult result = const DownloadYandexResult.noPermission();
    try {
      state = {
        ...state,
        key: DownloadProgress(
          progress: 0,
          displayName: file.name,
          yandexPath: file.path,
        ),
      };
      result = await DownloaderUseCase.downloadFileYandexWithProgress(
        file,
        localFolderRelativePath,
        client: client,
        isCancelled: () => _cancelled.contains(key),
        onProgress: (progress) {
          if (!state.containsKey(key)) return;
          state = {
            ...state,
            key: state[key]!.copyWith(progress: progress),
          };
        },
      );
    } catch (e, st) {
      log('Download failed: $e\n$st');
      result = DownloadYandexResult.error('$e');
    } finally {
      _clients.remove(key)?.close();
      _cancelled.remove(key);
      final newState = Map<String, DownloadProgress>.from(state);
      newState.remove(key);
      state = newState;
    }

    if (refreshLocalList) {
      await ref.read(localFilesProvider.notifier).refreshCurrent();
    }

    final files = ref.read(localFilesProvider).files;
    log('Local files after download: ${files.map((f) => f.path).join(', ')}');
    return result;
  }

  /// Отмена активной загрузки по пути Я.Диска или имени файла.
  void cancelDownload(String keyOrName) {
    String? key;
    if (state.containsKey(keyOrName)) {
      key = keyOrName;
    } else {
      for (final e in state.entries) {
        if (e.value.displayName == keyOrName) {
          key = e.key;
          break;
        }
      }
    }
    if (key == null) return;
    log('Cancel download: $key');
    _cancelled.add(key);
    try {
      _clients[key]?.close();
    } catch (_) {}
  }

  Future<void> startDownload(
    String fileName,
    List<int> bytes, {
    String? programTitle,
    String? episodeNumber,
  }) async {
    final key = fileName;
    state = {
      ...state,
      key: DownloadProgress(
        progress: 0,
        displayName: fileName,
        yandexPath: fileName,
      ),
    };
    final path = await _repo.pathForFile(fileName);

    await _repo.saveBytesWithProgress(
      path,
      bytes,
      programTitle: programTitle,
      episodeNumber: episodeNumber,
      onProgress: (progress) {
        if (!state.containsKey(key)) return;
        state = {
          ...state,
          key: state[key]!.copyWith(progress: progress),
        };
      },
    );
    final newState = Map<String, DownloadProgress>.from(state);
    newState.remove(key);
    state = newState;
    ref.read(localFilesProvider.notifier).init();
  }
}

final downloadProvider =
    StateNotifierProvider<MultiDownloadNotifier, Map<String, DownloadProgress>>(
      (ref) => MultiDownloadNotifier(ref: ref),
    );
