import 'dart:async';
import 'dart:io';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/modules/media_service/domain/repository/downloader_repository.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_novelty_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/local_cover_path_service.dart';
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
          novelFolderPaths: {},
          sortDescending: true,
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

    await _loadFolder(
      folderRelativePath: folderRelativePath,
      pathStack: oldStack,
    );
  }

  /// Перезагрузка текущей папки без сброса навигации.
  Future<void> refreshCurrent() async {
    await _loadFolder(
      folderRelativePath: state.currentPath,
      pathStack: List<String>.from(state.pathStack),
    );
  }

  Future<void> _loadFolder({
    required String folderRelativePath,
    required List<String> pathStack,
  }) async {
    state = state.copyWith(isLoad: true);
    List<LocalFileInfo> files = await _repo.listRelative(folderRelativePath);
    files = files.where((f) => !unvisibleDirs.contains(f.name)).toList();
    files = FolderNumberService.sortFoldersByNumberDesc(
      items: files,
      nameOf: (f) => f.name,
      isDirectory: (f) => f.isDerictory,
      descending: state.sortDescending,
    );
    final groupKey =
        FolderNoveltyService.groupKeyFromRelative(folderRelativePath);
    final novel = FolderNoveltyService.consumeNovelty(
      groupKey: groupKey,
      folders: files
          .where((f) => f.isDerictory)
          .map((f) => (path: f.path, name: f.name)),
    );
    state = state.copyWith(
      files: files,
      currentPath: folderRelativePath,
      pathStack: pathStack,
      isLoad: false,
      novelFolderPaths: novel,
    );
    unawaited(_warmupFolderCovers(files));
  }

  Future<void> _warmupFolderCovers(List<LocalFileInfo> files) async {
    final base = await getBasePath();
    const mapper = LocalCoverPathService();
    final dirs = files
        .where(
          (f) =>
              f.isDerictory && !CoverArtCache.isMusicFolderName(f.name),
        )
        .map(
          (f) => mapper.toDiskPath(
            localPath: f.path,
            downloadsBase: base,
          ),
        )
        .whereType<String>()
        .toList();
    if (dirs.isEmpty) return;
    log('Warmup local folder covers: ${dirs.length} dirs', name: 'cover');
    await CoverArtCache.instance.prefetchDirectories(dirs);
  }

  Future<void> goBack() async {
    if (state.pathStack.isNotEmpty) {
      final newStack = List<String>.from(state.pathStack);
      final lastPath = newStack.removeLast();
      await _loadFolder(
        folderRelativePath: lastPath,
        pathStack: newStack,
      );
    } else {
      await _loadFolder(folderRelativePath: '', pathStack: []);
    }
  }

  String getFolderName() {
    if (state.currentPath.isEmpty) return '';
    return p.basename(state.currentPath.replaceAll('\\', '/'));
  }

  void toggleSort() {
    final next = !state.sortDescending;
    state = state.copyWith(
      sortDescending: next,
      files: FolderNumberService.sortFoldersByNumberDesc(
        items: state.files,
        nameOf: (f) => f.name,
        isDirectory: (f) => f.isDerictory,
        descending: next,
      ),
    );
  }

  Future<void> deleteFile(LocalFileInfo fileInfo) async {
    try {
      await _repo.delete(fileInfo);
      await _navigateAfterDelete();
    } catch (e) {
      log('Error deleting file: $e');
    }
  }

  Future<void> deleteDirectory(String relativeDirPath) async {
    try {
      await _repo.deleteDirectory(relativeDirPath);
      await _navigateAfterDelete();
    } catch (e) {
      log('Error deleting directory: $e');
    }
  }

  /// После удаления: если текущая папка пуста/удалена — поднимаемся вверх.
  Future<void> _navigateAfterDelete() async {
    var stack = List<String>.from(state.pathStack);
    var path = state.currentPath;
    final base = await getBasePath();

    while (true) {
      final fullPath = path.isEmpty ? base : p.join(base, path);
      final exists = path.isEmpty || await Directory(fullPath).exists();

      if (exists) {
        var files = await _repo.listRelative(path);
        files = files.where((f) => !unvisibleDirs.contains(f.name)).toList();
        if (files.isNotEmpty || path.isEmpty) {
          await _loadFolder(folderRelativePath: path, pathStack: stack);
          return;
        }
      }

      if (stack.isEmpty) {
        await _loadFolder(folderRelativePath: '', pathStack: []);
        return;
      }
      path = stack.removeLast();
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
  final Set<String> novelFolderPaths;
  final bool sortDescending;
  LocalFilesState({
    required this.files,
    required this.currentPath,
    required this.pathStack,
    required this.isLoad,
    this.novelFolderPaths = const {},
    this.sortDescending = true,
  });

  LocalFilesState copyWith({
    List<LocalFileInfo>? files,
    String? currentPath,
    List<String>? pathStack,
    bool? isLoad,
    Set<String>? novelFolderPaths,
    bool? sortDescending,
  }) {
    return LocalFilesState(
      files: files ?? this.files,
      currentPath: currentPath ?? this.currentPath,
      pathStack: pathStack ?? this.pathStack,
      isLoad: isLoad ?? this.isLoad,
      novelFolderPaths: novelFolderPaths ?? this.novelFolderPaths,
      sortDescending: sortDescending ?? this.sortDescending,
    );
  }
}
