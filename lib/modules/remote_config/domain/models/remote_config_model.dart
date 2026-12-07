import 'package:fitplayer_flutter/modules/remote_config/domain/models/cloud_storage_mode.dart';

class RemoteConfigModel {
  const RemoteConfigModel({
    required this.isExamination,
    required this.backendBaseUrl,
    required this.fullContentFolder,
    required this.reviewContentFolder,
    required this.cloudStorageMode,
  });

  final bool isExamination;
  final String backendBaseUrl;
  final String fullContentFolder;
  final String reviewContentFolder;
  final CloudStorageMode cloudStorageMode;

  static const RemoteConfigModel defaults = RemoteConfigModel(
    isExamination: false,
    backendBaseUrl: 'http://179.66.187.247:8000',
    fullContentFolder: 'LM2',
    reviewContentFolder: 'LM',
    cloudStorageMode: CloudStorageMode.auto,
  );

  factory RemoteConfigModel.fromMap(Map<String, dynamic>? data) {
    if (data == null) return defaults;

    String readString(String key, String fallback) {
      final raw = data[key];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      return fallback;
    }

    return RemoteConfigModel(
      isExamination: data['is_examination'] == true,
      backendBaseUrl: readString(
        'backend_base_url',
        defaults.backendBaseUrl,
      ),
      fullContentFolder: readString(
        'full_content_folder',
        defaults.fullContentFolder,
      ),
      reviewContentFolder: readString(
        'review_content_folder',
        defaults.reviewContentFolder,
      ),
      cloudStorageMode: CloudStorageMode.fromWire(data['cloud_storage_mode']),
    );
  }

  Map<String, dynamic> toMap() => {
        'is_examination': isExamination,
        'backend_base_url': backendBaseUrl,
        'full_content_folder': fullContentFolder,
        'review_content_folder': reviewContentFolder,
        'cloud_storage_mode': cloudStorageMode.wireValue,
      };

  @override
  String toString() =>
      'RemoteConfig(is_examination=$isExamination, '
      'backend=$backendBaseUrl, full=$fullContentFolder, '
      'review=$reviewContentFolder, cloud=${cloudStorageMode.wireValue})';
}
