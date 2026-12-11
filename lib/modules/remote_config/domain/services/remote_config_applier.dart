import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/models/cloud_storage_mode.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/models/remote_config_model.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/active_remote_config.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/content_root_folder_resolver.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/feature_access_resolver.dart';

class RemoteConfigApplier {
  const RemoteConfigApplier();

  String apply({
    required RemoteConfigModel config,
    required bool isRu,
    CloudStorageRepository? cloud,
  }) {
    ActiveRemoteConfig.apply(config);
    ApiConfig.applyRemoteBaseUrl(config.backendBaseUrl);

    final root = const ContentRootFolderResolver().resolve(
      isExamination: config.isExamination,
      isRu: isRu,
      fullContentFolder: config.fullContentFolder,
      reviewContentFolder: config.reviewContentFolder,
    );
    baseFolderYandex = root;

    final fullAccess = const FeatureAccessResolver().isFullAccess(
      isExamination: config.isExamination,
      isRu: isRu,
    );

    final repo = cloud ?? CloudStorageRepository.shared;
    switch (config.cloudStorageMode) {
      case CloudStorageMode.auto:
        repo.setForcedProvider(null);
      case CloudStorageMode.yandex:
        repo.setForcedProvider(CloudProviderType.yandex);
      case CloudStorageMode.mail:
        repo.setForcedProvider(CloudProviderType.mailCloud);
    }

    log(
      'Remote config applied: root=$root, fullAccess=$fullAccess, '
      'mode=${config.cloudStorageMode.wireValue}, api=${ApiConfig.baseUrl}',
      name: 'remote_config',
    );
    return root;
  }
}
