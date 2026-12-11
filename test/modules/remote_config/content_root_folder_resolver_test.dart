import 'package:fitplayer_flutter/modules/remote_config/domain/models/cloud_storage_mode.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/models/remote_config_model.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/content_root_folder_resolver.dart';
import 'package:fitplayer_flutter/modules/remote_config/domain/services/feature_access_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const resolver = ContentRootFolderResolver();
  const access = FeatureAccessResolver();

  group('is_examination = false', () {
    test('всем full_content_folder', () {
      expect(
        resolver.resolve(
          isExamination: false,
          isRu: false,
          fullContentFolder: 'LM2',
          reviewContentFolder: 'LM',
        ),
        'LM2',
      );
    });

    test('полный доступ всем (РФ и не РФ)', () {
      expect(
        access.isFullAccess(isExamination: false, isRu: true),
        isTrue,
      );
      expect(
        access.isFullAccess(isExamination: false, isRu: false),
        isTrue,
      );
    });
  });

  group('is_examination = true', () {
    test('РФ → full', () {
      expect(
        resolver.resolve(
          isExamination: true,
          isRu: true,
          fullContentFolder: 'LM2',
          reviewContentFolder: 'LM',
        ),
        'LM2',
      );
    });

    test('не РФ → review', () {
      expect(
        resolver.resolve(
          isExamination: true,
          isRu: false,
          fullContentFolder: 'LM2',
          reviewContentFolder: 'LM',
        ),
        'LM',
      );
    });

    test('полный доступ только РФ', () {
      expect(
        access.isFullAccess(isExamination: true, isRu: true),
        isTrue,
      );
      expect(
        access.isFullAccess(isExamination: true, isRu: false),
        isFalse,
      );
    });
  });

  group('RemoteConfigModel', () {
    test('defaults', () {
      expect(RemoteConfigModel.defaults.isExamination, isFalse);
      expect(RemoteConfigModel.defaults.fullContentFolder, 'LM2');
      expect(RemoteConfigModel.defaults.reviewContentFolder, 'LM');
      expect(RemoteConfigModel.defaults.cloudStorageMode, CloudStorageMode.auto);
      expect(
        RemoteConfigModel.defaults.backendBaseUrl,
        'http://179.66.187.247:8000',
      );
    });

    test('fromMap / toMap roundtrip', () {
      final model = RemoteConfigModel.fromMap({
        'is_examination': true,
        'backend_base_url': 'http://10.0.0.1:8000',
        'full_content_folder': 'FULL',
        'review_content_folder': 'REVIEW',
        'cloud_storage_mode': 'mail',
      });
      expect(model.isExamination, isTrue);
      expect(model.backendBaseUrl, 'http://10.0.0.1:8000');
      expect(model.fullContentFolder, 'FULL');
      expect(model.reviewContentFolder, 'REVIEW');
      expect(model.cloudStorageMode, CloudStorageMode.mail);

      final again = RemoteConfigModel.fromMap(model.toMap());
      expect(again.toMap(), model.toMap());
    });

    test('cloud_storage_mode aliases', () {
      expect(
        CloudStorageMode.fromWire('yandex_disk'),
        CloudStorageMode.yandex,
      );
      expect(CloudStorageMode.fromWire('auto'), CloudStorageMode.auto);
      expect(CloudStorageMode.fromWire(null), CloudStorageMode.auto);
    });
  });
}
