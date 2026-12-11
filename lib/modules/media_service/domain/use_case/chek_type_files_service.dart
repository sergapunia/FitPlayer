import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:flutter/material.dart';

enum TypeFile { audio, video, pdf, dir }

class ChekTypeFilesService {
  static String mb(int bytes) => (bytes / 1048576).toStringAsFixed(0);
  static IconData getIconFileForType(String fileName, [TypeFile? typeDef]) {
    TypeFile? type = typeDef ?? chekTypeFileFromName(fileName);
    switch (type) {
      case null:
        return Icons.description_outlined;
      case TypeFile.audio:
        return Icons.audiotrack_rounded;
      case TypeFile.video:
        return Icons.videocam_outlined;
      case TypeFile.pdf:
        return Icons.picture_as_pdf_outlined;
      case TypeFile.dir:
        return Icons.folder_outlined;
    }
  }

  static Color getColorFileForType(String fileName, [TypeFile? typeDef]) {
    TypeFile? type = typeDef ?? chekTypeFileFromName(fileName);
    switch (type) {
      case null:
        return AppColors.secondaryText;
      case TypeFile.audio:
        return AppColors.ink;
      case TypeFile.video:
        return AppColors.ink;
      case TypeFile.pdf:
        return AppColors.secondaryText;
      case TypeFile.dir:
        return AppColors.ink;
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
        lower.endsWith('.flac') ||
        lower.endsWith('.opus') ||
        lower.endsWith('.ogg');
  }

  static bool _isVideoFile(String fileName) {
    final lower = fileName.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.mpg') ||
        lower.endsWith('.mpeg') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mkv');
  }

  static bool _isPdfFile(String fileName) {
    return fileName.toLowerCase().endsWith('.pdf');
  }
}
