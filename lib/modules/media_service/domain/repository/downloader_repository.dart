import 'dart:convert';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'dart:io';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

typedef ProgressCallback = void Function(double progress);

class DownloaderRepository {
  Future<Directory> downloadsDir([String? subDir]) async {
    final appDir = await getApplicationDocumentsDirectory();
    final path =
        subDir != null && subDir.isNotEmpty
            ? '${appDir.path}/downloads/$subDir'
            : '${appDir.path}/downloads';
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> pathForFile(String fileName,[String? dopDir]) async {
    final dir = await downloadsDir(dopDir);
    return '${dir.path}/$fileName';
  }

  Future<File> saveBytes(String fileName, List<int> bytes) async {
    final path = await pathForFile(fileName);
    final f = File(path);
    return f.writeAsBytes(bytes, flush: true);
  }

  // Future<File> saveBytesWithMeta(
  //   String fileName,
  //   List<int> bytes, {
  //   String? programTitle,
  //   String? episodeNumber,
  // }) async {
  //   final file = await saveBytes(fileName, bytes);
  //   try {
  //     final meta = {
  //       if (programTitle != null) 'programTitle': programTitle,
  //       if (episodeNumber != null) 'episodeNumber': episodeNumber,
  //     };
  //     if (meta.isNotEmpty) {
  //       final metaFile = File('${file.path}.meta.json');
  //       await metaFile.writeAsString(
  //         '{' +
  //             (programTitle != null ? '"programTitle":"$programTitle"' : '') +
  //             ((programTitle != null && episodeNumber != null) ? ',' : '') +
  //             (episodeNumber != null
  //                 ? '"episodeNumber":"$episodeNumber"'
  //                 : '') +
  //             '}',
  //         flush: true,
  //       );
  //     }
  //   } catch (_) {}
  //   return file;
  // }

  Future<File> saveBytesWithProgress(
    String fileName,
    List<int> bytes, {
    String? programTitle,
    String? episodeNumber,
    ProgressCallback? onProgress,
    int chunkSize = 2000, //8192,
  }) async {
    log('Saving bytes: $fileName, length: ${bytes.length}');
    final file = File(fileName);
    final total = bytes.length;
    var written = 0;
    final raf = await file.open(mode: FileMode.write);
    try {
      for (int start = 0; start < total; start += chunkSize) {
        int end = (start + chunkSize < total) ? start + chunkSize : total;
        await raf.writeFrom(bytes, start, end);
        log('File opened for writing: ${file.path}');
        written = end;
        if (onProgress != null) onProgress(written / total);
      }
    } catch (e) {
      log("Error save local file $e");
    } finally {
      await raf.close();
      log('File saved: ${file.path}, length = ${await file.length()}');
    }
    try {
      final meta = {
        if (programTitle != null) 'programTitle': programTitle,
        if (episodeNumber != null) 'episodeNumber': episodeNumber,
      };
      if (meta.isNotEmpty) {
        final metaFile = File('${file.path}.meta.json');
        await metaFile.writeAsString(jsonEncode(meta), flush: true);
      }
    } catch (_) {}
    return file;
  }

  Future<List<LocalFileInfo>> list() async {
    final dir = await downloadsDir();
    final entries = await dir.list().toList();
    log("GET local files from dir $dir, and entries $entries");
    final files = <LocalFileInfo>[];
    for (final e in entries) {
      if (e is File) {
        if (e.path.endsWith('.meta.json')) continue;
        final stat = await e.stat();
        String? program;
        String? episode;
        try {
          final metaFile = File('${e.path}.meta.json');
          if (await metaFile.exists()) {
            final content = await metaFile.readAsString();
            final programMatch = RegExp(
              '"programTitle"\s*:\s*"([^"]*)"',
            ).firstMatch(content);
            final episodeMatch = RegExp(
              '"episodeNumber"\s*:\s*"([^"]*)"',
            ).firstMatch(content);
            program = programMatch?.group(1);
            episode = episodeMatch?.group(1);
          }
        } catch (_) {}
        files.add(
          LocalFileInfo(
            isDerictory: false,
            name:
                e.uri.pathSegments.isNotEmpty
                    ? e.uri.pathSegments.last
                    : e.path.split('/').last,
            path: e.path,
            size: stat.size,
            modified: stat.modified,
            programTitle: program,
            episodeNumber: episode,
          ),
        );
      }
    }

    files.sort((a, b) => b.modified.compareTo(a.modified));
    return files;
  }

  Future<void> delete(LocalFileInfo f) async {
    final file = File(f.path);
    if (await file.exists()) {
      await file.delete();
    }
    final metaFile = File('${f.path}.meta.json');
    if (await metaFile.exists()) {
      await metaFile.delete();
    }
  }

  Future<void> deleteAll() async {
    final dir = await downloadsDir();
    if (await dir.exists()) {
      final entries = await dir.list().toList();
      for (final entry in entries) {
        if (entry is File) {
          await entry.delete();
        }
      }
    }
  }

  Future<void> open(LocalFileInfo f) async {
    await OpenFilex.open(f.path);
  }
}
