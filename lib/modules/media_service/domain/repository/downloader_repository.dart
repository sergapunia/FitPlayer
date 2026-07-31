import 'dart:convert';
import 'dart:io';

import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/local_file_meta_parser.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/yandex_path_mapper.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/local_files_use_case.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef ProgressCallback = void Function(double progress);

class DownloaderRepository {
  final LocalFileMetaParser _metaParser = const LocalFileMetaParser();
  final YandexPathMapper _pathMapper = const YandexPathMapper();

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

  Future<String> pathForFile(String fileName, [String? dopDir]) async {
    final dir = await downloadsDir(dopDir);
    return '${dir.path}/$fileName';
  }

  Future<File> saveBytes(String fileName, List<int> bytes) async {
    final path = await pathForFile(fileName);
    final f = File(path);
    return f.writeAsBytes(bytes, flush: true);
  }

  Future<File> saveBytesWithProgress(
    String fileName,
    List<int> bytes, {
    String? programTitle,
    String? episodeNumber,
    ProgressCallback? onProgress,
    int chunkSize = 2000,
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

  /// Файл уже записан стримом — только meta + File.
  Future<File> finalizeDownloadedFile(
    String absolutePath, {
    String? programTitle,
    String? episodeNumber,
  }) async {
    final file = File(absolutePath);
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
        if (e.path.endsWith('.meta.json') || e.path.endsWith('.partial')) {
          continue;
        }
        final info = await _fileInfoFromPath(e.path, isDirectory: false);
        if (info != null) files.add(info);
      }
    }

    files.sort((a, b) => b.modified.compareTo(a.modified));
    return files;
  }

  Future<List<LocalFileInfo>> listRelative(String relativePath) async {
    final baseDir = await downloadsDir();
    final path = p.join(baseDir.path, relativePath);
    final dir = Directory(path);
    log('GET local files from dir $dir');
    if (!await dir.exists()) {
      return [];
    }
    final entries = await dir.list().toList();
    final files = <LocalFileInfo>[];

    for (final e in entries) {
      if (e is File &&
          !e.path.endsWith('.meta.json') &&
          !e.path.endsWith('.partial')) {
        final info = await _fileInfoFromPath(e.path, isDirectory: false);
        if (info != null) files.add(info);
      } else if (e is Directory) {
        final info = await _fileInfoFromPath(e.path, isDirectory: true);
        if (info != null) files.add(info);
      }
    }
    files.sort((a, b) {
      if (a.isDerictory && !b.isDerictory) return -1;
      if (!a.isDerictory && b.isDerictory) return 1;
      return b.modified.compareTo(a.modified);
    });

    return LocalFilesUseCase.sortLocalFilesByNumbers(files);
  }

  Future<void> deleteDirectory(String relativeDirPath) async {
    final baseDir = await downloadsDir();
    final fullDirPath = p.join(baseDir.path, relativeDirPath);
    final directory = Directory(fullDirPath);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    await pruneEmptyParents(fullDirPath);
  }

  /// Удаляет пустые папки вверх от [deletedPath] до корня downloads.
  /// Папка «пустая», если внутри нет файлов (кроме .meta.json / .partial).
  Future<void> pruneEmptyParents(String deletedPath) async {
    final baseDir = await downloadsDir();
    final baseNorm = p.normalize(baseDir.path);
    var current = Directory(p.dirname(p.normalize(deletedPath)));

    while (true) {
      final currNorm = p.normalize(current.path);
      if (currNorm == baseNorm) break;
      if (!p.isWithin(baseNorm, currNorm) && currNorm != baseNorm) break;

      if (!await current.exists()) {
        current = Directory(p.dirname(currNorm));
        continue;
      }

      if (await _directoryHasContent(current)) break;

      final parent = Directory(p.dirname(currNorm));
      try {
        await current.delete(recursive: true);
        log('Pruned empty folder: $currNorm', name: 'downloads');
      } catch (e) {
        log('Failed to prune $currNorm: $e', name: 'downloads');
        break;
      }
      current = parent;
    }
  }

  Future<bool> _directoryHasContent(Directory dir) async {
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final path = entity.path;
        if (path.endsWith('.meta.json') || path.endsWith('.partial')) {
          continue;
        }
        return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<LocalFileInfo?> getLocalFileInfoIfExists(
    String yandexPath,
    bool isDir,
  ) async {
    final relativePath = _pathMapper.toRelativePath(yandexPath);
    final baseDir = await downloadsDir();
    final fullPath = p.join(baseDir.path, relativePath);
    return _fileInfoFromPath(fullPath, isDirectory: isDir);
  }

  Future<LocalFileInfo?> getFileWithNameAndPath(
    String name,
    String relativePath,
  ) async {
    final baseDir = await downloadsDir();
    final fullPath = p.join(baseDir.path, relativePath, name);
    return _fileInfoFromPath(fullPath, isDirectory: false);
  }

  Future<LocalFileInfo?> _fileInfoFromPath(
    String fullPath, {
    required bool isDirectory,
  }) async {
    if (isDirectory) {
      final dir = Directory(fullPath);
      if (!await dir.exists()) return null;
      final stat = await dir.stat();
      return LocalFileInfo(
        isDerictory: true,
        name: p.basename(fullPath),
        path: fullPath,
        size: 0,
        modified: stat.modified,
        programTitle: null,
        episodeNumber: null,
      );
    }

    final file = File(fullPath);
    if (!await file.exists()) return null;
    final stat = await file.stat();
    final meta = await _metaParser.readMeta(fullPath);
    return LocalFileInfo(
      isDerictory: false,
      name: p.basename(fullPath),
      path: fullPath,
      size: stat.size,
      modified: stat.modified,
      programTitle: meta.programTitle,
      episodeNumber: meta.episodeNumber,
    );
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
    await pruneEmptyParents(f.path);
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
