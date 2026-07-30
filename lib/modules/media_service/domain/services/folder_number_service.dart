/// Номер в названии папки/файла («BODYBALANCE  100» → 100).
class FolderNumberService {
  FolderNumberService._();

  static final RegExp _digits = RegExp(r'(\d+)');

  /// Берём последнее число в имени — типичный номер выпуска.
  static int? numberFromName(String name) {
    final matches = _digits.allMatches(name).toList();
    if (matches.isEmpty) return null;
    return int.tryParse(matches.last.group(1)!);
  }

  static int _cmpDescByNumber(String a, String b) {
    final na = numberFromName(a) ?? 0;
    final nb = numberFromName(b) ?? 0;
    return nb.compareTo(na);
  }

  /// Папки с номером (desc) → остальные папки → файлы с номером (desc) → остальное.
  static List<T> sortFoldersByNumberDesc<T>({
    required List<T> items,
    required String Function(T) nameOf,
    required bool Function(T) isDirectory,
  }) {
    final numberedDirs = <T>[];
    final otherDirs = <T>[];
    final numberedFiles = <T>[];
    final otherFiles = <T>[];

    for (final item in items) {
      final hasNumber = numberFromName(nameOf(item)) != null;
      if (isDirectory(item)) {
        if (hasNumber) {
          numberedDirs.add(item);
        } else {
          otherDirs.add(item);
        }
      } else if (hasNumber) {
        numberedFiles.add(item);
      } else {
        otherFiles.add(item);
      }
    }

    numberedDirs.sort((a, b) => _cmpDescByNumber(nameOf(a), nameOf(b)));
    otherDirs.sort((a, b) => nameOf(a).compareTo(nameOf(b)));
    numberedFiles.sort((a, b) => _cmpDescByNumber(nameOf(a), nameOf(b)));

    return [
      ...numberedDirs,
      ...otherDirs,
      ...numberedFiles,
      ...otherFiles,
    ];
  }
}
