import 'dart:io';

/// Парсинг sidecar `.meta.json` для локальных файлов.
class LocalFileMetaParser {
  const LocalFileMetaParser();

  static final RegExp _programTitleRe = RegExp(r'"programTitle"\s*:\s*"([^"]*)"');
  static final RegExp _episodeNumberRe =
      RegExp(r'"episodeNumber"\s*:\s*"([^"]*)"');

  Future<({String? programTitle, String? episodeNumber})> readMeta(
    String filePath,
  ) async {
    try {
      final metaFile = File('$filePath.meta.json');
      if (!await metaFile.exists()) {
        return (programTitle: null, episodeNumber: null);
      }
      final content = await metaFile.readAsString();
      return (
        programTitle: _programTitleRe.firstMatch(content)?.group(1),
        episodeNumber: _episodeNumberRe.firstMatch(content)?.group(1),
      );
    } catch (_) {
      return (programTitle: null, episodeNumber: null);
    }
  }
}
