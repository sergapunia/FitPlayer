import 'dart:io';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/download_yandex_result.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/download_completion.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:http/http.dart' as http;

class DownloadCancelledException implements Exception {
  @override
  String toString() => 'DownloadCancelledException';
}

class DownloaderUseCase {
  static final DownloaderRepository _repo = DownloaderRepository();
  static final CloudStorageRepository _cloud = CloudStorageRepository.shared;
  static const DownloadCompletion _completion = DownloadCompletion();

  static Future<Directory> getDownloadsDir([String? subDir]) async {
    return await _repo.downloadsDir(subDir);
  }

  static Future<bool> requestStoragePermission() async {
    return true;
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
      if (isCancelled()) return const DownloadYandexResult.cancelled();

      final finalPath = await DownloaderRepository().pathForFile(
        file.name,
        pathSaveLocal,
      );
      final finalFile = File(finalPath);
      if (await finalFile.exists()) {
        final existing = await finalFile.length();
        if (_completion.isComplete(
          existingBytes: existing,
          expectedSize: file.size,
        )) {
          onProgress(1.0);
          log('Skip download, file already complete: ${file.path}');
          return DownloadYandexResult.success(finalFile);
        }
        await finalFile.delete();
      }

      log('Start download file from cloud ${file.path}');
      final url = await _cloud.getDownloadUrl(path: file.path);
      if (isCancelled()) return const DownloadYandexResult.cancelled();

      partial = File('$finalPath.partial');
      var resumeFrom = 0;
      if (await partial.exists()) {
        resumeFrom = await partial.length();
      }

      final request = http.Request('GET', url);
      final authHeaders = _cloud.authHeadersForUrl(url.toString());
      if (authHeaders != null) request.headers.addAll(authHeaders);
      if (resumeFrom > 0) {
        request.headers['Range'] = 'bytes=$resumeFrom-';
      }
      final response = await httpClient.send(request);
      if (isCancelled()) return const DownloadYandexResult.cancelled();

      if (response.statusCode < 200 || response.statusCode > 299) {
        throw Exception('Download failed: ${response.statusCode}');
      }

      final isPartial = response.statusCode == 206;
      if (!isPartial && resumeFrom > 0 && await partial.exists()) {
        await partial.delete();
        resumeFrom = 0;
      }

      final contentLength = response.contentLength ?? 0;
      final totalKnown = _completion.totalKnown(
        isPartial: isPartial,
        resumeFrom: resumeFrom,
        contentLength: contentLength,
      );
      await partial.parent.create(recursive: true);
      final sink = partial.openWrite(
        mode: isPartial && resumeFrom > 0 ? FileMode.append : FileMode.write,
      );
      var received = resumeFrom;
      try {
        await for (final chunk in response.stream) {
          if (isCancelled()) {
            throw DownloadCancelledException();
          }
          sink.add(chunk);
          received += chunk.length;
          if (totalKnown > 0) {
            onProgress((received / totalKnown).clamp(0.0, 0.99));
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

      if (!_completion.matchesExpected(
        receivedBytes: received,
        contentLength: totalKnown,
        expectedSize: file.size,
      )) {
        throw Exception(
          'Download size mismatch: received=$received '
          'contentLength=$totalKnown expected=${file.size}',
        );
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
      return const DownloadYandexResult.cancelled();
    } catch (e) {
      if (isCancelled()) {
        return const DownloadYandexResult.cancelled();
      }
      log('Error download file $e');
      return DownloadYandexResult.error('$e');
    } finally {
      if (ownedClient) {
        httpClient.close();
      }
    }
  }
}
