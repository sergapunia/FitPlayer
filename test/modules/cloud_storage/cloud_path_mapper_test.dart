import 'package:fitplayer_flutter/main.dart' as app;
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_config.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/yandex_path_mapper.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/services/yandex_disc_browse_service.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mapper = CloudPathMapper();
  const localMapper = YandexPathMapper();
  const browse = YandexDiscBrowseService();

  setUp(() {
    app.baseFolderYandex = 'LM';
  });

  test('канонический путь ↔ Mail.ru сохраняет структуру', () {
    expect(mapper.toMailCloudPath('disk:/LM/'), '/LM');
    expect(mapper.toMailCloudPath('disk:/LM/BODY/101'), '/LM/BODY/101');
    expect(mapper.fromMailCloudPath('/LM/BODY/101'), 'disk:/LM/BODY/101');
    expect(mapper.fromMailCloudPath('/'), mapper.canonicalRoot);
  });

  test('fromMailCloudPath для папок даёт trailing slash как у Яндекса', () {
    expect(mapper.fromMailCloudPath('/LM'), 'disk:/LM/');
    expect(
      mapper.fromMailCloudPath('/LM', isDirectory: true),
      'disk:/LM/',
    );
    expect(
      mapper.fromMailCloudPath('/LM/BODY', isDirectory: true),
      'disk:/LM/BODY/',
    );
    expect(
      mapper.fromMailCloudPath('/LM/BODY/track.mp3', isDirectory: false),
      'disk:/LM/BODY/track.mp3',
    );
  });

  test('ensureDirectoryPath и filterFiles совместимы после маппинга Mail', () {
    const defaultPath = 'disk:/LM/';
    final folderPath = mapper.fromMailCloudPath('/LM', isDirectory: true);
    expect(folderPath, defaultPath);
    expect(folderPath.startsWith(defaultPath), isTrue);

    final nested = mapper.fromMailCloudPath('/LM/BODY', isDirectory: true);
    expect(nested.startsWith(defaultPath), isTrue);

    final files = browse.filterFiles(
      list: [
        DiskResource(
          name: 'BODY',
          path: nested,
          type: 'dir',
          size: 0,
          modified: DateTime.utc(2024),
        ),
      ],
      currentPath: folderPath,
      defaultPath: defaultPath,
      baseFolder: 'LM',
    );
    expect(files, hasLength(1));
  });

  test('roundtrip path mapping', () {
    const original = 'disk:/LM/PROGRAM/42/track.mp3';
    final mail = mapper.toMailCloudPath(original);
    expect(mapper.fromMailCloudPath(mail), original);
  });

  test('локальный relative path одинаков для disk:/LM/ и disk:/LM', () {
    expect(localMapper.toRelativePath('disk:/LM/BODY/a.mp3'), 'BODY/a.mp3');
    expect(localMapper.toRelativePath('disk:/LM/BODY/a.mp3'), 'BODY/a.mp3');
    expect(localMapper.toRelativePath('disk:/LM'), '');
    expect(localMapper.toRelativePath('disk:/LM/'), '');
  });

  test('скачанный файл с Яндекса находится по каноническому пути Mail', () {
    const canonical = 'disk:/LM/BODY/track.mp3';
    final fromYandex = localMapper.toRelativePath(canonical);
    final fromMailMapped = localMapper.toRelativePath(
      mapper.fromMailCloudPath('/LM/BODY/track.mp3'),
    );
    expect(fromYandex, fromMailMapped);
    expect(fromYandex, 'BODY/track.mp3');
  });

  test('isMailCloudUrl / isYandexUrl', () {
    expect(
      mapper.isMailCloudUrl('https://${MailCloudConfig.webDavHost}/LM/a.mp3'),
      isTrue,
    );
    expect(mapper.isYandexUrl('https://downloader.disk.yandex.ru/disk/x'), isTrue);
    expect(mapper.isMailCloudUrl('https://downloader.disk.yandex.ru/disk/x'), isFalse);
  });
}
