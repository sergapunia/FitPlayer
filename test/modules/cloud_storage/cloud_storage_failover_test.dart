import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProvider implements CloudStorageProvider {
  _FakeProvider({
    required this.type,
    this.available = true,
    this.files = const [],
    this.throwOnFetch = false,
    this.throwOnDownload = false,
    this.fetchError,
  });

  @override
  final CloudProviderType type;
  bool available;
  List<DiskResource> files;
  bool throwOnFetch;
  bool throwOnDownload;
  Object? fetchError;
  int fetchCalls = 0;
  int downloadCalls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<DiskInfo> fetchDiskInfo() async {
    return DiskInfo(
      trashSize: 0,
      totalSpace: 100,
      usedSpace: 10,
      systemFolders: SystemFolders(applications: '', downloads: ''),
    );
  }

  @override
  Future<List<DiskResource>> fetchFiles({required String canonicalPath}) async {
    fetchCalls++;
    if (fetchError != null) throw fetchError!;
    if (throwOnFetch) throw Exception('${type.name} fetch failed');
    return files;
  }

  @override
  Future<Uri> getDownloadUrl({required String canonicalPath}) async {
    downloadCalls++;
    if (throwOnDownload) throw Exception('${type.name} download failed');
    return Uri.parse('https://example.test/${type.name}$canonicalPath');
  }

  @override
  Future<Uri> getDirectVideoUrl({required String canonicalPath}) {
    return getDownloadUrl(canonicalPath: canonicalPath);
  }

  @override
  Future<String?> findAlbumArt(String trackName, String canonicalFolderPath) async {
    return null;
  }

  @override
  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String canonicalPath,
  }) async =>
      files;

  @override
  void invalidateListCache([String? canonicalPath]) {}
}

DiskResource _dir(String name, String path) => DiskResource(
      name: name,
      path: path,
      type: 'dir',
      size: 0,
      modified: DateTime.utc(2024),
    );

void main() {
  group('CloudStorageRepository complementary', () {
    test('при ошибке Яндекса список берётся из Mail', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        throwOnFetch: true,
        files: [_dir('from-yandex', 'disk:/LM/from-yandex')],
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [_dir('from-mail', 'disk:/LM/from-mail')],
      );
      final repo = CloudStorageRepository(
        primary: yandex,
        fallback: mail,
        failoverCooldown: const Duration(minutes: 2),
      );

      final files = await repo.fetchFiles(path: 'disk:/LM/');
      expect(files.single.name, 'from-mail');
      expect(repo.activeProvider, CloudProviderType.mailCloud);
      expect(yandex.fetchCalls, 1);
      expect(mail.fetchCalls, 1);
    });

    test('Auto всегда спрашивает оба диска и объединяет списки', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        files: [
          _dir('only-yandex', 'disk:/LM/only-yandex/'),
          _dir('shared', 'disk:/LM/shared/'),
        ],
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [
          _dir('only-mail', 'disk:/LM/only-mail/'),
          _dir('shared-mail', 'disk:/LM/shared/'),
        ],
      );
      final repo = CloudStorageRepository(primary: yandex, fallback: mail);

      final files = await repo.fetchFiles(path: 'disk:/LM/');
      final names = files.map((e) => e.name).toSet();
      expect(names, {'only-yandex', 'shared', 'only-mail'});
      expect(yandex.fetchCalls, 1);
      expect(mail.fetchCalls, 1);
    });

    test('complementary:false — первый успешный провайдер, без merge', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        files: [_dir('y', 'disk:/LM2/y/')],
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [_dir('m', 'disk:/LM2/m/')],
      );
      final repo = CloudStorageRepository(primary: yandex, fallback: mail);

      final files = await repo.fetchFiles(
        path: 'disk:/LM2/',
        complementary: false,
      );
      expect(files.single.name, 'y');
      expect(yandex.fetchCalls, 1);
      expect(mail.fetchCalls, 0);
    });

    test('после сбоя Яндекса листинг всё равно снова пробует оба диска', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        throwOnFetch: true,
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [_dir('mail', 'disk:/LM/mail')],
      );
      final repo = CloudStorageRepository(
        primary: yandex,
        fallback: mail,
        failoverCooldown: const Duration(minutes: 5),
      );

      await repo.fetchFiles(path: 'disk:/LM/');
      yandex.fetchCalls = 0;
      mail.fetchCalls = 0;

      final again = await repo.fetchFiles(path: 'disk:/LM/');
      expect(again.single.name, 'mail');
      expect(yandex.fetchCalls, 1);
      expect(mail.fetchCalls, 1);
    });

    test('404 Яндекса не включает cooldown и не ставит Mail первым', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        fetchError: Exception('Status code: 404'),
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [_dir('mail', 'disk:/LM/mail')],
      );
      final repo = CloudStorageRepository(
        primary: yandex,
        fallback: mail,
        failoverCooldown: const Duration(minutes: 5),
      );

      final files = await repo.fetchFiles(path: 'disk:/LM/missing');
      expect(files.single.name, 'mail');
      expect(repo.isPrimaryInCooldown, isFalse);
      expect(repo.activeProvider, CloudProviderType.mailCloud);

      yandex.fetchCalls = 0;
      mail.fetchCalls = 0;
      await repo.fetchFiles(
        path: 'disk:/LM/missing',
        complementary: false,
      );
      expect(yandex.fetchCalls, 1);
      expect(mail.fetchCalls, 1);
    });

    test('если скачивание на Яндексе падает — URL берётся из Mail', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        throwOnDownload: true,
      );
      final mail = _FakeProvider(type: CloudProviderType.mailCloud);
      final repo = CloudStorageRepository(primary: yandex, fallback: mail);

      final uri = await repo.getDownloadUrl(path: 'disk:/LM/a.mp3');
      expect(uri.host, 'example.test');
      expect(uri.path, contains('mailCloud'));
      expect(repo.activeProvider, CloudProviderType.mailCloud);
    });

    test('forced Mail игнорирует Яндекс даже если он доступен', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        files: [_dir('y', 'disk:/LM/y')],
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [_dir('m', 'disk:/LM/m')],
      );
      final repo = CloudStorageRepository(primary: yandex, fallback: mail);
      repo.setForcedProvider(CloudProviderType.mailCloud);

      final files = await repo.fetchFiles(path: 'disk:/LM/');
      expect(files.single.name, 'm');
      expect(yandex.fetchCalls, 0);
      expect(mail.fetchCalls, 1);
    });

    test('cycleForcedProvider проходит Auto → Я → M → Auto', () {
      final repo = CloudStorageRepository(
        primary: _FakeProvider(type: CloudProviderType.yandex),
        fallback: _FakeProvider(type: CloudProviderType.mailCloud),
      );
      expect(repo.forcedProvider, isNull);
      expect(repo.cycleForcedProvider(), CloudProviderType.yandex);
      expect(repo.cycleForcedProvider(), CloudProviderType.mailCloud);
      expect(repo.cycleForcedProvider(), isNull);
      expect(repo.isAutoMode, isTrue);
    });

    test('failover обновляет activeProviderNotifier для UI', () async {
      final yandex = _FakeProvider(
        type: CloudProviderType.yandex,
        throwOnFetch: true,
      );
      final mail = _FakeProvider(
        type: CloudProviderType.mailCloud,
        files: [_dir('mail', 'disk:/LM/mail')],
      );
      final repo = CloudStorageRepository(primary: yandex, fallback: mail);

      CloudProviderType? notified;
      repo.activeProviderNotifier.addListener(() {
        notified = repo.activeProviderNotifier.value;
      });

      await repo.fetchFiles(path: 'disk:/LM/');
      expect(repo.activeProvider, CloudProviderType.mailCloud);
      expect(notified, CloudProviderType.mailCloud);
      expect(repo.activeProviderNotifier.value, CloudProviderType.mailCloud);
    });

    test('previewHeadersForUrl для Mail возвращает Basic Auth', () {
      final repo = CloudStorageRepository();
      final headers = repo.previewHeadersForUrl(
        'https://webdav.cloud.mail.ru/LM/a.jpg',
      );
      expect(headers, isNotNull);
      expect(headers!['Authorization'], startsWith('Basic '));
      expect(
        repo.authHeadersForUrl('https://webdav.cloud.mail.ru/LM/a.mp3'),
        isNotNull,
      );
    });
  });
}
