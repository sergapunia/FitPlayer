import 'package:flutter/material.dart';

enum TypeFile { audio, video, pdf, dir }

class ChekTypeFilesService {
  static String mb(int bytes) => (bytes / 1048576).toStringAsFixed(0);
  static IconData getIconFileForType(String fileName, [TypeFile? typeDef]) {
    TypeFile? type = typeDef ?? chekTypeFileFromName(fileName);
    switch (type) {
      case null:
        return Icons.description;
      case TypeFile.audio:
        return Icons.audio_file;
      case TypeFile.video:
        return Icons.video_file;
      case TypeFile.pdf:
        return Icons.picture_as_pdf;
      case TypeFile.dir:
        return Icons.folder;
    }
  }

  static Color getColorFileForType(String fileName, [TypeFile? typeDef]) {
    TypeFile? type = typeDef ?? chekTypeFileFromName(fileName);
    switch (type) {
      case null:
        return Colors.blueGrey;
      case TypeFile.audio:
        return Colors.orange;
      case TypeFile.video:
        return Colors.purple;
      case TypeFile.pdf:
        return Colors.red;
      case TypeFile.dir:
        return Colors.amber.shade700;
    }
  }

  static TypeFile? chekTypeFileFromName(String fileName) {
    if (_isVideoFile(fileName)) {
      return TypeFile.video;
    } else if (_isAudioFile(fileName)) {
      return TypeFile.audio;
    } else if (_isPdfFile(fileName)) {
      return TypeFile.pdf;
    } else {
      return null;
    }
  }

  static bool _isAudioFile(String fileName) {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.mp3') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.wma') ||
        lower.endsWith('.mpeg') ||
        lower.endsWith('.ogg');
  }

  static bool _isVideoFile(String fileName) {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.mpg') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv');
  }

  static bool _isPdfFile(String fileName) {
    return fileName.toLowerCase().endsWith('.pdf');
  }
}
