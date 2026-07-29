import 'dart:io';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path/path.dart' as p;

import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/use_case/downloader_use_case.dart';

final localFilesProvider =
    StateNotifierProvider<LocalFilesNotifier, LocalFilesState>(
      (ref) => LocalFilesNotifier(ref: ref),
    );

class LocalFilesNotifier extends StateNotifier<LocalFilesState> {
  final Ref ref;
  final List<String> unvisibleDirs = ["data"];
  final DownloaderRepository _repo = DownloaderRepository();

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

    List<LocalFileInfo> files = await _repo.listRelative(folderRelativePath);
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

  Future<void> deleteFile(LocalFileInfo fileInfo) async {
    try {
      await _repo.delete(fileInfo);
      await init();
    } catch (e) {
      log('Error deleting file: $e');
    }
  }

  Future<void> deleteDirectory(String relativeDirPath) async {
    try {
      await _repo.deleteDirectory(relativeDirPath);
      await init();
    } catch (e) {
      log('Error deleting directory: $e');
    }
  }

  Future<LocalFileInfo?> getLocalFileInfoIfExists(
    String yandexPath,
    bool isDir,
  ) async {
    return _repo.getLocalFileInfoIfExists(yandexPath, isDir);
  }

  Future<LocalFileInfo?> getFileWithNameAndPath(
    String name,
    String relativePath,
  ) async {
    return _repo.getFileWithNameAndPath(name, relativePath);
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
