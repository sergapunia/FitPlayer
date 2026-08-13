// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/episode_access_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disc_repo.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/services/yandex_disc_browse_service.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/programms_name_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

final yandexDiscState = StateNotifierProvider<YandexNotifier, YandexDiscState>(
  (ref) => YandexNotifier(ref: ref),
);

String _baseFolder = baseFolderYandex;
String _defaultPat = "disk:/$_baseFolder/";

class YandexNotifier extends StateNotifier<YandexDiscState> {
  Ref ref;
  final String _debugToken =
      'y0__xD38uWWARienjgg3unRuRN1P24dtXS1yJ-GXDCTtx97tGBCaQ';
  final YandexDiscRepository _repo = YandexDiscRepository();
  final YandexDiscBrowseService _browse = const YandexDiscBrowseService();

  YandexNotifier({required this.ref})
    : super(
        YandexDiscState(
          files: [],
          currentPath: _defaultPat,
          pathStack: [],
          loading: false,
          novelFolderPaths: {},
          lockedFolderPaths: {},
          sortDescending: true,
        ),
      ) {
    init();
  }
  Future<void> init() async {
    state = state.copyWith(pathStack: [], currentPath: _defaultPat);
    if (_debugToken.isNotEmpty) {
      _repo.configure(_debugToken);
      await loadFiles();
      ref
          .read(programmsNameProvider.notifier)
          .update((o) => state.files.map((e) => e.name).toList());
      log("Update list programms : ${ref.read(programmsNameProvider)}");
    } else {
      state = state.copyWith(errorMessage: 'Токен не указан', loading: false);
    }
  }

  Future<void> loadFiles() async {
    state = state.copyWith(loading: true, files: [], errorMessage: null);
    try {
      final list = await _repo.fetchFiles(path: state.currentPath);
      final filteredList = _browse.filterFiles(
        list: list,
        currentPath: state.currentPath,
        defaultPath: _defaultPat,
        baseFolder: _baseFolder,
      );
      final withCovers = await _repo.enrichWithFolderCovers(
        files: filteredList,
        currentPath: state.currentPath,
      );
      final sorted = FolderNumberService.sortFoldersByNumberDesc(
        items: withCovers,
        nameOf: (f) => f.name,
        isDirectory: (f) => f.type == 'dir',
        descending: state.sortDescending,
      );
      var novel = <String>{};
      var locked = <String>{};
      if (EpisodeAccessService.isProgramEpisodeList(
        state.currentPath,
        _baseFolder,
      )) {
        final groupKey = state.currentPath
            .substring('disk:/$_baseFolder/'.length)
            .replaceAll(RegExp(r'^/+'), '')
            .split('/')
            .first;
        final access = EpisodeAccessService.evaluate(
          groupKey: groupKey,
          folders: sorted
              .where((f) => f.type == 'dir')
              .map((f) => (path: f.path, name: f.name)),
          bypass: ref.read(premiumProvider).isAdmin,
        );
        novel = access.novelPaths;
        locked = access.lockedPaths;
        if (novel.isNotEmpty || locked.isNotEmpty) {
          log(
            'Episode access $groupKey: locked=${locked.length}, '
            'novel=${novel.length}',
            name: 'episode.access',
          );
        }
      }
      final withPreview = sorted.where((f) => f.preview != null).length;
      log(
        'Loaded ${sorted.length} items, $withPreview with preview '
        'at ${state.currentPath}',
        name: 'cover',
      );
      state = state.copyWith(
        files: sorted,
        loading: false,
        novelFolderPaths: novel,
        lockedFolderPaths: locked,
      );
    } catch (e) {
      state = state.copyWith(
        errorMessage: "Error load files yandex: $e",
        loading: false,
        novelFolderPaths: {},
        lockedFolderPaths: {},
      );
    }
  }

  bool isFolderLocked(String path) {
    if (ref.read(premiumProvider).isAdmin) return false;
    return state.lockedFolderPaths.contains(path);
  }

  void toggleSort() {
    final next = !state.sortDescending;
    state = state.copyWith(
      sortDescending: next,
      files: FolderNumberService.sortFoldersByNumberDesc(
        items: state.files,
        nameOf: (f) => f.name,
        isDirectory: (f) => f.type == 'dir',
        descending: next,
      ),
    );
  }

  void openFolder(DiskResource folder) {
    if (isFolderLocked(folder.path)) {
      log('Blocked locked episode: ${folder.path}', name: 'episode.access');
      return;
    }
    if (_browse.canOpenFolder(
      folder: folder,
      defaultPath: _defaultPat,
      baseFolder: _baseFolder,
    )) {
      log("Open Folder: from ${state.currentPath} to ${folder.path}");
      List<String> oldStack = [...state.pathStack];
      oldStack.add(state.currentPath);
      state = state.copyWith(currentPath: folder.path, pathStack: oldStack);
      log("Stack path: ${state.pathStack}");
      loadFiles();
    }
  }

  void goBack() {
    if (state.pathStack.isNotEmpty) {
      final newStack = List<String>.from(state.pathStack);
      final lastPath = newStack.removeLast();
      state = state.copyWith(currentPath: lastPath, pathStack: newStack);
    } else {
      state = state.copyWith(currentPath: _defaultPat);
    }
    loadFiles();
  }

  String getFolderName() {
    return _browse.folderName(
      currentPath: state.currentPath,
      defaultPath: _defaultPat,
      baseFolder: _baseFolder,
    );
  }
}

class YandexDiscState {
  final List<DiskResource> files;
  final String? errorMessage;
  final String currentPath;
  final List<String> pathStack;
  final bool loading;
  final Set<String> novelFolderPaths;
  final Set<String> lockedFolderPaths;
  final bool sortDescending;
  YandexDiscState({
    required this.files,
    this.errorMessage,
    required this.currentPath,
    required this.pathStack,
    required this.loading,
    this.novelFolderPaths = const {},
    this.lockedFolderPaths = const {},
    this.sortDescending = true,
  });

  YandexDiscState copyWith({
    List<DiskResource>? files,
    String? errorMessage,
    String? currentPath,
    List<String>? pathStack,
    bool? loading,
    Set<String>? novelFolderPaths,
    Set<String>? lockedFolderPaths,
    bool? sortDescending,
  }) {
    return YandexDiscState(
      files: files ?? this.files,
      errorMessage: errorMessage ?? this.errorMessage,
      currentPath: currentPath ?? this.currentPath,
      pathStack: pathStack ?? this.pathStack,
      loading: loading ?? this.loading,
      novelFolderPaths: novelFolderPaths ?? this.novelFolderPaths,
      lockedFolderPaths: lockedFolderPaths ?? this.lockedFolderPaths,
      sortDescending: sortDescending ?? this.sortDescending,
    );
  }
}
