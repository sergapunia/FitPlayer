import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_config.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_webdav_api.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/models/mail_cloud_item.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/repository/mail_cloud_repository.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/services/mail_cloud_browse_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  final api = MailCloudWebDavApi();
  final repo = MailCloudRepository.shared;
  const browse = MailCloudBrowseService();

  setUpAll(() {
    expect(
      MailCloudConfig.isConfigured,
      isTrue,
      reason: 'Заполните email и appPassword в MailCloudConfig',
    );
  });

  group('MailCloudBrowseService', () {
    test('normalizePath и parentPath', () {
      expect(browse.normalizePath(''), '/');
      expect(browse.normalizePath('LM/'), '/LM');
      expect(browse.normalizePath('/LM/BODY/'), '/LM/BODY');
      expect(browse.parentPath('/LM/BODY'), '/LM');
      expect(browse.parentPath('/LM'), '/');
      expect(browse.parentPath('/'), isNull);
      expect(browse.fileName('/LM/track.mp3'), 'track.mp3');
    });
  });

  group('MailCloudWebDavApi live', () {
    late List<MailCloudItem> rootItems;

    setUpAll(() async {
      rootItems = await api.listDirectory('/');
    });

    test('fetchDiskInfo возвращает квоту', () async {
      final info = await api.fetchDiskInfo();
      expect(info.totalSpace, greaterThan(0));
      expect(info.usedSpace, greaterThanOrEqualTo(0));
      expect(info.usedSpace, lessThanOrEqualTo(info.totalSpace));
      // ignore: avoid_print
      print('Mail quota: used=${info.usedSpace} total=${info.totalSpace}');
    });

    test('listDirectory(/) возвращает элементы', () {
      expect(rootItems, isNotEmpty);
      for (final item in rootItems) {
        expect(item.name, isNotEmpty);
        expect(item.path.startsWith('/'), isTrue);
        expect(item.path.contains('//'), isFalse);
      }
      // ignore: avoid_print
      print(
        'Root (${rootItems.length}): '
        '${rootItems.map((e) => '${e.isDir ? "dir" : "file"}:${e.name}').join(", ")}',
      );
    });

    test('вложенный listDirectory у первой папки работает', () async {
      final dirs = rootItems.where((e) => e.isDir).toList();
      expect(dirs, isNotEmpty);
      final children = await api.listDirectory(dirs.first.path);
      expect(children, isNotEmpty);
      for (final child in children) {
        expect(child.path.startsWith(dirs.first.path), isTrue);
      }
      // ignore: avoid_print
      print(
        '${dirs.first.name}/ (${children.length}): '
        '${children.take(8).map((e) => e.name).join(", ")}',
      );
    });

    test('наличие LM2/LM (нужно для паритета с Яндексом)', () {
      final base = rootItems.where(
        (e) => e.isDir && (e.name == 'LM2' || e.name == 'LM'),
      );
      // ignore: avoid_print
      print(
        base.isEmpty
            ? 'WARN: в корне нет LM2/LM — скопируйте ту же структуру, что на Яндекс.Диске'
            : 'OK: найдена ${base.map((e) => e.name).join(", ")}',
      );
      expect(base, isNotEmpty);
    });

    test('buildFileUri и GET с Basic Auth отдают файл', () async {
      final filePath = await _findAnyFile(api, rootItems);
      expect(filePath, isNotNull, reason: 'В облаке нет ни одного файла');

      final uri = api.buildFileUri(filePath!);
      expect(uri.host, MailCloudConfig.webDavHost);
      expect(uri.scheme, 'https');

      final response = await http
          .get(uri, headers: {
            ...api.authHeaders,
            'Range': 'bytes=0-1023',
          })
          .timeout(MailCloudConfig.requestTimeout);

      expect(
        response.statusCode,
        anyOf(200, 206),
        reason:
            'body=${response.body.length > 200 ? response.body.substring(0, 200) : response.body}',
      );
      expect(response.bodyBytes, isNotEmpty);
      // ignore: avoid_print
      print(
        'Download OK: $filePath -> HTTP ${response.statusCode}, '
        '${response.bodyBytes.length} bytes',
      );
    });
  });

  group('MailCloudRepository live', () {
    test('fetchFiles кэширует и отдает DiskResource', () async {
      repo.invalidateListCache();
      final first = await repo.fetchFiles(path: '/');
      expect(first, isNotEmpty);
      expect(first.first.path.startsWith('/'), isTrue);
      expect(first.first.type, anyOf('dir', 'file'));

      final cached = await repo.fetchFiles(path: '/');
      expect(cached.length, first.length);
      expect(cached.map((e) => e.path).toList(), first.map((e) => e.path).toList());
    });

    test('getDownloadUrl строит webdav URL', () async {
      final uri = await repo.getDownloadUrl(path: '/LM/test.mp3');
      expect(uri.toString(), contains('webdav.cloud.mail.ru'));
      expect(uri.path, '/LM/test.mp3');
      expect(repo.authHeaders['Authorization'], startsWith('Basic '));
    });
  });
}

Future<String?> _findAnyFile(
  MailCloudWebDavApi api,
  List<MailCloudItem> root,
) async {
  for (final item in root) {
    if (!item.isDir) return item.path;
  }
  for (final dir in root.where((e) => e.isDir)) {
    final kids = await api.listDirectory(dir.path);
    for (final item in kids) {
      if (!item.isDir) return item.path;
    }
    for (final sub in kids.where((e) => e.isDir).take(5)) {
      final deep = await api.listDirectory(sub.path);
      for (final item in deep) {
        if (!item.isDir) return item.path;
      }
    }
  }
  return null;
}
