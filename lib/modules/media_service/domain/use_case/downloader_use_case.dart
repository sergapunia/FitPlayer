import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/download_yandex_result.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

class DownloadCancelledException implements Exception {
  @override
  String toString() => 'DownloadCancelledException';
}

class DownloaderUseCase {
  static final DownloaderRepository _repo = DownloaderRepository();
  static final CloudStorageRepository _cloud = CloudStorageRepository.shared;

  static Future<Directory> getDownloadsDir([String? subDir]) async {
    return await _repo.downloadsDir(subDir);
  }

  static Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) {
      return true;
    }

    final deviceInfo = await DeviceInfoPlugin().androidInfo;
    final sdkInt = deviceInfo.version.sdkInt;
    if (sdkInt >= 33) {
      final imageStatus = await Permission.photos.request();
      final videoStatus = await Permission.videos.request();
      final audioStatus = await Permission.audio.request();
      return imageStatus.isGranted &&
          videoStatus.isGranted &&
          audioStatus.isGranted;
    } else if (sdkInt >= 30) {
      final status = await Permission.manageExternalStorage.request();
      return status.isGranted;
    } else {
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

  /// Стримит во временный `.partial`, по завершении переименовывает.
  static Future<DownloadYandexResult> downloadFileYandexWithProgress(
    DiskResource file,
    String pathSaveLocal, {
    required ProgressCallback onProgress,
    required bool Function() isCancelled,
    http.Client? client,
  }) async {
    File? partial;
    final ownedClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      if (await requestStoragePermission() != true) {
        log('Not permission storage!');
        return const DownloadYandexResult.noPermission();
      }
      if (isCancelled()) return const DownloadYandexResult.cancelled();

      log('Start download file from cloud ${file.path}');
      final url = await _cloud.getDownloadUrl(path: file.path);
      if (isCancelled()) return const DownloadYandexResult.cancelled();

      final request = http.Request('GET', url);
      final authHeaders = _cloud.authHeadersForUrl(url.toString());
      if (authHeaders != null) request.headers.addAll(authHeaders);
      final response = await httpClient.send(request);
      if (isCancelled()) return const DownloadYandexResult.cancelled();

      if (response.statusCode < 200 || response.statusCode > 299) {
        throw Exception('Download failed: ${response.statusCode}');
      }
      final contentLength = response.contentLength ?? 0;
      final finalPath = await DownloaderRepository().pathForFile(
        file.name,
        pathSaveLocal,
      );
      partial = File('$finalPath.partial');
      if (await partial.exists()) {
        await partial.delete();
      }
      final finalFile = File(finalPath);
      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partial.parent.create(recursive: true);
      final sink = partial.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream) {
          if (isCancelled()) {
            throw DownloadCancelledException();
          }
          sink.add(chunk);
          received += chunk.length;
          if (contentLength > 0) {
            onProgress((received / contentLength).clamp(0.0, 0.99));
          } else {
            onProgress(0.5);
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (isCancelled()) {
        throw DownloadCancelledException();
      }

      await partial.rename(finalPath);
      partial = null;

      String? programTitle;
      String? episodeNumber;
      final name = file.name;
      final epRegex = RegExp(r'(?:Выпуск\s+|#)(\d+)');
      final epMatch = epRegex.firstMatch(name);
      if (epMatch != null) episodeNumber = epMatch.group(1);
      final progRegex = RegExp(r'^([^\-]+)\s*-');
      final progMatch = progRegex.firstMatch(name);
      if (progMatch != null) programTitle = progMatch.group(1)?.trim();

      final local = await DownloaderRepository().finalizeDownloadedFile(
        finalPath,
        programTitle: programTitle,
        episodeNumber: episodeNumber,
      );
      onProgress(1.0);
      log('File yandex download success!');
      return DownloadYandexResult.success(local);
    } on DownloadCancelledException {
      log('Download cancelled: ${file.path}');
      try {
        if (partial != null && await partial.exists()) {
          await partial.delete();
        }
      } catch (_) {}
      return const DownloadYandexResult.cancelled();
    } catch (e) {
      if (isCancelled()) {
        try {
          if (partial != null && await partial.exists()) {
            await partial.delete();
          }
        } catch (_) {}
        return const DownloadYandexResult.cancelled();
      }
      log('Error download file $e');
      try {
        if (partial != null && await partial.exists()) {
          await partial.delete();
        }
      } catch (_) {}
      return DownloadYandexResult.error('$e');
    } finally {
      if (ownedClient) {
        httpClient.close();
      }
    }
  }
}
