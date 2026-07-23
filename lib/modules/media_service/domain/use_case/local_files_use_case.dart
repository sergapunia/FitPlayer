import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';

class LocalFilesUseCase {
  static List<LocalFileInfo> sortLocalFilesByNumbers(
    List<LocalFileInfo> files,
  ) {
    List<LocalFileInfo> unnamedFiles = [];
    List<LocalFileInfo> namedFiles = [];

    for (LocalFileInfo f in files) {
      int? number = getNumberFile(f.name);
      if (number == null) {
        unnamedFiles.add(f);
      } else {
        namedFiles.add(f);
      }
    }
    
    namedFiles.sort((a, b) {
      int na = getNumberFile(a.name) ?? 0;
      int nb = getNumberFile(b.name) ?? 0;
      return na.compareTo(nb);
    });
    return [...namedFiles, ...unnamedFiles];
  }

  static int? getNumberFile(String name) {
    final regex = RegExp(r'0*\.?(\d+)');
    final match = regex.firstMatch(name);
    if (match != null) {
      return int.tryParse(match.group(1)!);
    }
    return null;
  }
}
