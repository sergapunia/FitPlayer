// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/programms_name_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

final yandexDiscState = StateNotifierProvider<YandexNotifier, YandexDiscState>(
  (ref) => YandexNotifier(ref: ref),
);

String _baseFolder = "$baseFolderYandex";
String _defaultPat = "disk:/$_baseFolder/";

class YandexNotifier extends StateNotifier<YandexDiscState> {
  Ref ref;
  final String _debugToken =
      'y0__xD38uWWARienjgg3unRuRN1P24dtXS1yJ-GXDCTtx97tGBCaQ';

  YandexNotifier({required this.ref})
    : super(
        YandexDiscState(
          files: [],
          currentPath: _defaultPat,
          pathStack: [],
          loading: false,
        ),
      ) {
    init();
  }
  Future<void> init() async {
    state = state.copyWith(pathStack: [], currentPath: _defaultPat);
    if (_debugToken.isNotEmpty) {
      YandexDiskAPI.shared.configure(_debugToken);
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
      final list = await YandexDiskAPI.shared.fetchFiles(
        path: state.currentPath,
      );
      final filteredList =
          list.where((file) {
            if (state.currentPath.startsWith(_defaultPat)) {
              return true;
            }
            return file.name == _baseFolder && file.type == 'dir';
          }).toList();
      state = state.copyWith(files: filteredList, loading: false);
    } catch (e) {
      state = state.copyWith(
        errorMessage: "Error load files yandex: $e",
        loading: false,
      );
    }
  }

  void openFolder(DiskResource folder) {
    if (folder.path.startsWith(_defaultPat) || folder.name == _baseFolder) {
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
    if (state.currentPath == _defaultPat) {
      return _baseFolder;
    }
    final pathParts = state.currentPath.split('/');
    final cleanParts =
        pathParts
            .where(
              (part) =>
                  part.isNotEmpty && part != 'disk:' && part != _baseFolder,
            )
            .toList();
    if (cleanParts.isEmpty) {
      return _baseFolder;
    }
    return cleanParts.last;
  }
}

class YandexDiscState {
  final List<DiskResource> files;
  final String? errorMessage;
  final String currentPath;
  final List<String> pathStack;
  final bool loading;
  YandexDiscState({
    required this.files,
    this.errorMessage,
    required this.currentPath,
    required this.pathStack,
    required this.loading,
  });

  YandexDiscState copyWith({
    List<DiskResource>? files,
    String? errorMessage,
    String? currentPath,
    List<String>? pathStack,
    bool? loading,
  }) {
    return YandexDiscState(
      files: files ?? this.files,
      errorMessage: errorMessage ?? this.errorMessage,
      currentPath: currentPath ?? this.currentPath,
      pathStack: pathStack ?? this.pathStack,
      loading: loading ?? this.loading,
    );
  }
}
