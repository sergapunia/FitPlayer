import 'dart:io';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/local_files_use_case.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path/path.dart' as p;

import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/downloader_use_case.dart.dart';

final localFilesProvider =
    StateNotifierProvider<LocalFilesNotifier, LocalFilesState>(
      (ref) => LocalFilesNotifier(ref: ref),
    );

class LocalFilesNotifier extends StateNotifier<LocalFilesState> {
  final Ref ref;
  final List<String> unvisibleDirs = ["data"];

  LocalFilesNotifier({required this.ref})
    : super(
        LocalFilesState(
          files: [],
          currentPath: '',
          pathStack: [],
          isLoad: true,
        ),
      ) {
    init();
  }
  Future<void> init() async {
    state = state.copyWith(isLoad: true);
    await openFolder('');
  }

  Future<void> _printDir(Directory directory, String indent) async {
    final entities = directory.listSync();
    for (var entity in entities) {
      final name = p.basename(entity.path);
      if (entity is File) {
        log('$indent- File: $name');
      } else if (entity is Directory) {
        log('$indent+ Dir: $name');
        await _printDir(entity, '$indent  ');
      }
    }
  }

  Future<void> printLocalFileStructure([String relativePath = '']) async {
    final baseDir = await DownloaderUseCase.getDownloadsDir();
    final path = p.join(baseDir.path, relativePath);
    final dir = Directory(path);
    if (!await dir.exists()) {
      log('Directory does not exist: $path');
      return;
    }
    log('Local files structure from: $path');
    await _printDir(dir, '');
  }

  Future<String> getBasePath() async {
    final baseDir = await DownloaderUseCase.getDownloadsDir();
    return baseDir.path;
  }

  Future<void> openFolder(String folderRelativePath) async {
    state = state.copyWith(isLoad: true);
    List<String> oldStack = [...state.pathStack];

    if (state.currentPath != folderRelativePath) {
      if (state.currentPath.isNotEmpty || folderRelativePath.isNotEmpty) {
        oldStack.add(state.currentPath);
      }
    }

    List<LocalFileInfo> files = await _listFiles(folderRelativePath);
    files = files.where((f) => !unvisibleDirs.contains(f.name)).toList();
    final currentPath = folderRelativePath;
    state = state.copyWith(
      files: files,
      currentPath: currentPath,
      pathStack: oldStack,
      isLoad: false,
    );
  }

  Future<void> goBack() async {
    if (state.pathStack.isNotEmpty) {
      final newStack = List<String>.from(state.pathStack);
      final lastPath = newStack.removeLast();
      await openFolder(lastPath);
      state = state.copyWith(pathStack: newStack);
    } else {
      await openFolder('');
      state = state.copyWith(pathStack: []);
    }
  }

  Future<List<LocalFileInfo>> _listFiles(String relativePath) async {
    final baseDir = await DownloaderUseCase.getDownloadsDir();
    final path = p.join(baseDir.path, relativePath);
    final dir = Directory(path);
    log('GET local files from dir $dir');
    if (!await dir.exists()) {
      return [];
    }
    final entries = await dir.list().toList();
    List<LocalFileInfo> files = <LocalFileInfo>[];

    for (var e in entries) {
      if (e is File && !e.path.endsWith('.meta.json')) {
        final stat = await e.stat();
        String? program;
        String? episode;
        try {
          final metaFile = File('${e.path}.meta.json');
          if (await metaFile.exists()) {
            final content = await metaFile.readAsString();
            final programMatch = RegExp(
              '"programTitle"\\s*:\\s*"([^"]*)"',
            ).firstMatch(content);
            final episodeMatch = RegExp(
              '"episodeNumber"\\s*:\\s*"([^"]*)"',
            ).firstMatch(content);
            program = programMatch?.group(1);
            episode = episodeMatch?.group(1);
          }
        } catch (_) {}
        files.add(
          LocalFileInfo(
            isDerictory: false,
            name: p.basename(e.path),
            path: e.path,
            size: stat.size,
            modified: stat.modified,
            programTitle: program,
            episodeNumber: episode,
          ),
        );
      } else if (e is Directory) {
        final stat = await e.stat();
        files.add(
          LocalFileInfo(
            isDerictory: true,
            name: p.basename(e.path),
            path: e.path,
            size: 0,
            modified: stat.modified,
            programTitle: null,
            episodeNumber: null,
          ),
        );
      }
    }
    files.sort((a, b) {
      if (a.isDerictory && !b.isDerictory) return -1;
      if (!a.isDerictory && b.isDerictory) return 1;
      return b.modified.compareTo(a.modified);
    });

    return LocalFilesUseCase.sortLocalFilesByNumbers(files);
  }

  Future<void> deleteFile(LocalFileInfo fileInfo) async {
    try {
      await DownloaderRepository().delete(fileInfo);
      await init();
    } catch (e) {
      log('Error deleting file: $e');
    }
  }

  Future<void> deleteDirectory(String relativeDirPath) async {
    try {
      final baseDir = await DownloaderUseCase.getDownloadsDir();
      final fullDirPath = p.join(baseDir.path, relativeDirPath);
      final directory = Directory(fullDirPath);
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
      await init();
    } catch (e) {
      log('Error deleting directory: $e');
    }
  }

  Future<LocalFileInfo?> getLocalFileInfoIfExists(
    String yandexPath,
    bool isDir,
  ) async {
    String prefix = 'disk:/$baseFolderYandex/';
    String relativePath =
        yandexPath.startsWith(prefix)
            ? yandexPath.substring(prefix.length)
            : yandexPath;
    final baseDir = await DownloaderUseCase.getDownloadsDir();
    final fullPath = p.join(baseDir.path, relativePath);

    if (isDir) {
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
    } else {
      final file = File(fullPath);
      if (!await file.exists()) return null;

      final stat = await file.stat();

      String? program;
      String? episode;
      try {
        final metaFile = File('$fullPath.meta.json');
        if (await metaFile.exists()) {
          final content = await metaFile.readAsString();
          final programMatch = RegExp(
            '"programTitle"\\s*:\\s*"([^"]*)"',
          ).firstMatch(content);
          final episodeMatch = RegExp(
            '"episodeNumber"\\s*:\\s*"([^"]*)"',
          ).firstMatch(content);
          program = programMatch?.group(1);
          episode = episodeMatch?.group(1);
        }
      } catch (_) {}
      return LocalFileInfo(
        isDerictory: false,
        name: p.basename(fullPath),
        path: fullPath,
        size: stat.size,
        modified: stat.modified,
        programTitle: program,
        episodeNumber: episode,
      );
    }
  }

  Future<LocalFileInfo?> getFileWithNameAndPath(
    String name,
    String relativePath,
  ) async {
    final baseDir = await DownloaderUseCase.getDownloadsDir();
    final fullPath = p.join(baseDir.path, relativePath, name);
    final file = File(fullPath);

    if (!await file.exists()) {
      return null;
    }

    final stat = await file.stat();

    String? program;
    String? episode;
    try {
      final metaFile = File('$fullPath.meta.json');
      if (await metaFile.exists()) {
        final content = await metaFile.readAsString();
        final programMatch = RegExp(
          '"programTitle"\\s*:\\s*"([^"]*)"',
        ).firstMatch(content);
        final episodeMatch = RegExp(
          '"episodeNumber"\\s*:\\s*"([^"]*)"',
        ).firstMatch(content);
        program = programMatch?.group(1);
        episode = episodeMatch?.group(1);
      }
    } catch (_) {
      // ignore meta parsing errors
    }

    return LocalFileInfo(
      isDerictory: false,
      name: name,
      path: fullPath,
      size: stat.size,
      modified: stat.modified,
      programTitle: program,
      episodeNumber: episode,
    );
  }
}

class LocalFilesState {
  final List<LocalFileInfo> files;
  final String currentPath;
  final List<String> pathStack;
  final bool isLoad;
  LocalFilesState({
    required this.files,
    required this.currentPath,
    required this.pathStack,
    required this.isLoad,
  });

  LocalFilesState copyWith({
    List<LocalFileInfo>? files,
    String? currentPath,
    List<String>? pathStack,
    bool? isLoad,
  }) {
    return LocalFilesState(
      files: files ?? this.files,
      currentPath: currentPath ?? this.currentPath,
      pathStack: pathStack ?? this.pathStack,
      isLoad: isLoad ?? this.isLoad,
    );
  }
}
