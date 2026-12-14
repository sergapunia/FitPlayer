// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:async';

import 'package:fitplayer_flutter/core/constants/cloud_secrets.dart';
import 'package:fitplayer_flutter/core/domain/services/cloud_request_retry.dart';
import 'package:fitplayer_flutter/core/domain/services/debug_cache_reset_service.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/riverpod/cloud_source_switch_access_provider.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/services/yandex_disc_browse_service.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/programms_name_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

final yandexDiscState = StateNotifierProvider<YandexNotifier, YandexDiscState>(
  (ref) => YandexNotifier(ref: ref),
);

String get _baseFolder => baseFolderYandex;
String get _defaultPat => "disk:/$_baseFolder/";

class YandexNotifier extends StateNotifier<YandexDiscState> {
  Ref ref;
  final String _debugToken = CloudSecrets.yandexOAuthToken;
  final CloudStorageRepository _cloud = CloudStorageRepository.shared;
  final YandexDiscBrowseService _browse = const YandexDiscBrowseService();
  int _loadGen = 0;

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
          activeProvider: CloudProviderType.yandex,
          coverEpoch: 0,
        ),
      ) {
    init();
  }
  Future<void> init() async {
    state = state.copyWith(pathStack: [], currentPath: _defaultPat);
    if (_debugToken.isNotEmpty) {
      _cloud.configureYandex(_debugToken);
    }
    await loadFiles();
    if (state.files.isNotEmpty) {
      ref
          .read(programmsNameProvider.notifier)
          .update((o) => state.files.map((e) => e.name).toList());
      log("Update list programms : ${ref.read(programmsNameProvider)}");
    }
  }

  Future<void> loadFiles({bool forceRefresh = false}) async {
    final gen = ++_loadGen;
    final path = state.currentPath;
    // Листинг всегда свежий: файлы в папках могут добавляться.
    _cloud.invalidateListCache(path);
    if (forceRefresh) {
      _cloud.resetFailover();
      CoverArtCache.instance.invalidateMisses();
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      final list = await _cloud.fetchFiles(path: path);
      if (gen != _loadGen) return;
      final filteredList = _browse.filterFiles(
        list: list,
        currentPath: path,
        defaultPath: _defaultPat,
        baseFolder: _baseFolder,
      );
      final withCovers = await _cloud.enrichWithFolderCovers(
        files: filteredList,
        currentPath: path,
      );
      if (gen != _loadGen) return;
      final sorted = FolderNumberService.sortFoldersByNumberDesc(
        items: withCovers,
        nameOf: (f) => f.name,
        isDirectory: (f) => f.type == 'dir',
        descending: state.sortDescending,
      );
      final withPreview = sorted.where((f) => f.preview != null).length;
      log(
        'Loaded ${sorted.length} items ($withPreview with preview) '
        'from ${_cloud.activeProvider.displayName} at $path',
        name: 'cover',
      );
      state = state.copyWith(
        files: sorted,
        loading: false,
        novelFolderPaths: {},
        lockedFolderPaths: {},
        activeProvider: _cloud.activeProvider,
        coverEpoch: state.coverEpoch + 1,
      );
      unawaited(_warmupFolderCovers(sorted, gen));
    } catch (e) {
      if (gen != _loadGen) return;
      state = state.copyWith(
        errorMessage: _listingErrorMessage(e),
        loading: false,
        novelFolderPaths: {},
        lockedFolderPaths: {},
        activeProvider: _cloud.activeProvider,
      );
    }
  }

  String _listingErrorMessage(Object error) {
    if (CloudRequestRetry.isNotFound(error)) {
      return 'Папка не найдена на Яндексе. '
          'Проверьте режим облака или потяните вниз, чтобы обновить.';
    }
    return 'Ошибка загрузки файлов: $error';
  }

  Future<void> _warmupFolderCovers(List<DiskResource> files, int gen) async {
    final dirs = files
        .where(
          (f) =>
              f.type == 'dir' &&
              (f.preview == null || f.preview!.isEmpty) &&
              !CoverArtCache.isMusicFolderName(f.name),
        )
        .toList();
    if (dirs.isEmpty) return;
    log(
      'Warmup folder covers: ${dirs.length} dirs',
      name: 'cover',
    );
    final arts = await CoverArtCache.instance.prefetchDirectories(
      dirs.map((d) => d.path).toList(),
    );
    if (gen != _loadGen || arts.isEmpty) return;

    var changed = false;
    final updated = <DiskResource>[];
    for (final file in state.files) {
      final key = file.path.endsWith('/')
          ? file.path.substring(0, file.path.length - 1)
          : file.path;
      final art = arts[key];
      if (art != null &&
          art.networkUrl != null &&
          art.networkUrl!.isNotEmpty &&
          (file.preview == null || file.preview!.isEmpty)) {
        updated.add(file.copyWith(preview: art.networkUrl));
        changed = true;
      } else {
        updated.add(file);
      }
    }
    if (gen != _loadGen) return;
    state = state.copyWith(
      files: changed ? updated : null,
      coverEpoch: state.coverEpoch + 1,
    );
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

  Future<void> cycleCloudProvider() async {
    if (!ref.read(canSelectCloudSourceProvider)) return;
    _cloud.cycleForcedProvider();
    await loadFiles(forceRefresh: true);
  }

  Future<void> resetAllCache() async {
    if (!ref.read(canSelectCloudSourceProvider)) return;
    await const DebugCacheResetService().resetAll();
    await loadFiles(forceRefresh: true);
  }

  CloudProviderType? get forcedCloudProvider => _cloud.forcedProvider;

  void openFolder(DiskResource folder) {
    if (_browse.canOpenFolder(
      folder: folder,
      defaultPath: _defaultPat,
      baseFolder: _baseFolder,
    )) {
      final nextPath = folder.type == 'dir' && !folder.path.endsWith('/')
          ? '${folder.path}/'
          : folder.path;
      log("Open Folder: from ${state.currentPath} to $nextPath");
      List<String> oldStack = [...state.pathStack];
      oldStack.add(state.currentPath);
      state = state.copyWith(currentPath: nextPath, pathStack: oldStack);
      log("Stack path: ${state.pathStack}");
      loadFiles();
    }
  }

  void syncActiveProviderFromCloud() {
    final current = _cloud.activeProvider;
    if (state.activeProvider != current) {
      state = state.copyWith(activeProvider: current);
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

  void goToRoot() {
    if (state.currentPath == _defaultPat && state.pathStack.isEmpty) return;
    state = state.copyWith(currentPath: _defaultPat, pathStack: []);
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
  final CloudProviderType activeProvider;
  final int coverEpoch;
  YandexDiscState({
    required this.files,
    this.errorMessage,
    required this.currentPath,
    required this.pathStack,
    required this.loading,
    this.novelFolderPaths = const {},
    this.lockedFolderPaths = const {},
    this.sortDescending = true,
    this.activeProvider = CloudProviderType.yandex,
    this.coverEpoch = 0,
  });

  YandexDiscState copyWith({
    List<DiskResource>? files,
    String? errorMessage,
    bool clearError = false,
    String? currentPath,
    List<String>? pathStack,
    bool? loading,
    Set<String>? novelFolderPaths,
    Set<String>? lockedFolderPaths,
    bool? sortDescending,
    CloudProviderType? activeProvider,
    int? coverEpoch,
  }) {
    return YandexDiscState(
      files: files ?? this.files,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      currentPath: currentPath ?? this.currentPath,
      pathStack: pathStack ?? this.pathStack,
      loading: loading ?? this.loading,
      novelFolderPaths: novelFolderPaths ?? this.novelFolderPaths,
      lockedFolderPaths: lockedFolderPaths ?? this.lockedFolderPaths,
      sortDescending: sortDescending ?? this.sortDescending,
      activeProvider: activeProvider ?? this.activeProvider,
      coverEpoch: coverEpoch ?? this.coverEpoch,
    );
  }
}
