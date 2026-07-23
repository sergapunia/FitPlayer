import 'package:intl/intl.dart';

class LocalFileInfo {
  final String name;
  final String path;
  final int size;
  final DateTime modified;
  final String? programTitle;
  final String? episodeNumber;
  final bool isDerictory;

  const LocalFileInfo({
    required this.isDerictory,
    required this.name,
    required this.path,
    required this.size,
    required this.modified,
    this.programTitle,
    this.episodeNumber,
  });

  String get sizeHuman {
    if (size < 1024) return '$size B';
    final kb = size / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(1)} GB';
  }

  String get modifiedHuman => DateFormat('dd.MM.yyyy HH:mm').format(modified);
}
