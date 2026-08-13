import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';

class LocalFilesUseCase {
  static List<LocalFileInfo> sortLocalFilesByNumbers(
    List<LocalFileInfo> files, {
    bool descending = true,
  }) {
    return FolderNumberService.sortFoldersByNumberDesc(
      items: files,
      nameOf: (f) => f.name,
      isDirectory: (f) => f.isDerictory,
      descending: descending,
    );
  }

  static int? getNumberFile(String name) {
    return FolderNumberService.numberFromName(name);
  }
}
