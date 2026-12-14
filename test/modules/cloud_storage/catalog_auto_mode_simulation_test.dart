import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/main.dart' as app;
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_listing_merger.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_cover_picker.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_cover_resolver.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_number_service.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/domain/services/yandex_disc_browse_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Каталог-двойник: пути → содержимое.
class CatalogProvider implements CloudStorageProvider {
  CatalogProvider({
    required this.type,
    required this.tree,
    this.available = true,
    this.notFoundPaths = const {},
    this.failPaths = const {},
  });

  @override
  final CloudProviderType type;
  final Map<String, List<DiskResource>> tree;
  final bool available;
  final Set<String> notFoundPaths;
  final Set<String> failPaths;
  final List<String> fetchedPaths = [];

  String _key(String path) {
    var key = path.trim();
    if (key.endsWith('/') && key.length > 1) {
      key = key.substring(0, key.length - 1);
    }
    return key;
  }

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<DiskInfo> fetchDiskInfo() async {
    return DiskInfo(
      trashSize: 0,
      totalSpace: 1,
      usedSpace: 0,
      systemFolders: SystemFolders(applications: '', downloads: ''),
    );
  }

  @override
  Future<List<DiskResource>> fetchFiles({required String canonicalPath}) async {
    fetchedPaths.add(canonicalPath);
    final key = _key(canonicalPath);
    if (failPaths.contains(key) || failPaths.contains(canonicalPath)) {
      throw Exception('${type.name} fetch failed at $canonicalPath');
    }
    if (notFoundPaths.contains(key) || notFoundPaths.contains(canonicalPath)) {
      throw Exception('Status code: 404');
    }
    final listing = tree[key] ?? tree[canonicalPath] ?? tree['$key/'];
    if (listing == null) {
      throw Exception('Status code: 404');
    }
    return List<DiskResource>.from(listing);
  }

  @override
  Future<Uri> getDownloadUrl({required String canonicalPath}) async {
    return Uri.parse('https://cdn.test/${type.name}$canonicalPath');
  }

  @override
  Future<Uri> getDirectVideoUrl({required String canonicalPath}) {
    return getDownloadUrl(canonicalPath: canonicalPath);
  }

  @override
  Future<String?> findAlbumArt(
    String trackName,
    String canonicalFolderPath,
  ) async {
    return null;
  }

  @override
  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String canonicalPath,
  }) async {
    String? folderCover;
    for (final file in files) {
      if (file.preview == null || file.preview!.isEmpty) continue;
      final n = file.name.toLowerCase();
      if (n.contains('masterclass') || n.contains('master')) {
        folderCover = file.preview;
        break;
      }
      folderCover ??= file.preview;
    }
    if (folderCover == null) return files;
    return files.map((file) {
      if (file.preview != null && file.preview!.isNotEmpty) return file;
      final n = file.name.toLowerCase();
      if (n.endsWith('.mp3') ||
          n.endsWith('.m4a') ||
          n.endsWith('.flac')) {
        return file;
      }
      if (file.type == 'dir' && CoverArtCache.isMusicFolderName(file.name)) {
        return file;
      }
      if (file.type == 'dir' ||
          n.endsWith('.mp4') ||
          n.endsWith('.m4v') ||
          n.endsWith('.pdf')) {
        return file.copyWith(preview: folderCover);
      }
      return file;
    }).toList();
  }

  @override
  void invalidateListCache([String? canonicalPath]) {}
}

DiskResource _dir(String name, String path, {String? preview}) => DiskResource(
      name: name,
      path: path,
      type: 'dir',
      size: 0,
      modified: DateTime.utc(2024),
      preview: preview,
    );

DiskResource _file(
  String name,
  String path, {
  String? preview,
  int size = 100,
}) =>
    DiskResource(
      name: name,
      path: path,
      type: 'file',
      size: size,
      modified: DateTime.utc(2024),
      preview: preview,
    );

/// Реалистичное дерево: корень программ → курсы → релизы → видео/MUSIC.
Map<String, List<DiskResource>> yandexCatalog() {
  return {
    'disk:/LM2': [
      _dir('PILATES 03', 'disk:/LM2/PILATES 03/'),
      _dir('BODYPUMP 100', 'disk:/LM2/BODYPUMP 100/'),
      _dir('BODYBALANCE 42', 'disk:/LM2/BODYBALANCE 42/'),
      _dir('STRETCH', 'disk:/LM2/STRETCH/'),
    ],
    'disk:/LM2/PILATES 03': [
      _dir('Release 12', 'disk:/LM2/PILATES 03/Release 12/'),
      _dir('Release 11', 'disk:/LM2/PILATES 03/Release 11/'),
      _file(
        'PILATES 03 Masterclass.m4v',
        'disk:/LM2/PILATES 03/PILATES 03 Masterclass.m4v',
        preview: 'https://downloader.disk.yandex.ru/preview/pilates-master',
      ),
    ],
    'disk:/LM2/PILATES 03/Release 12': [
      _file(
        'PILATES 03 Release 12.m4v',
        'disk:/LM2/PILATES 03/Release 12/PILATES 03 Release 12.m4v',
        preview: 'https://downloader.disk.yandex.ru/preview/pilates-r12',
      ),
      _dir('MUSIC', 'disk:/LM2/PILATES 03/Release 12/MUSIC/'),
      _file(
        'notes.pdf',
        'disk:/LM2/PILATES 03/Release 12/notes.pdf',
        preview: 'https://downloader.disk.yandex.ru/preview/pilates-pdf',
      ),
    ],
    'disk:/LM2/PILATES 03/Release 12/MUSIC': [
      _file('01 Intro.mp3', 'disk:/LM2/PILATES 03/Release 12/MUSIC/01 Intro.mp3'),
      _file('02 Track.mp3', 'disk:/LM2/PILATES 03/Release 12/MUSIC/02 Track.mp3'),
    ],
    'disk:/LM2/PILATES 03/Release 11': [
      _file(
        'PILATES 03 Release 11.mp4',
        'disk:/LM2/PILATES 03/Release 11/PILATES 03 Release 11.mp4',
        preview: 'https://downloader.disk.yandex.ru/preview/pilates-r11',
      ),
      _dir('MUSIC', 'disk:/LM2/PILATES 03/Release 11/MUSIC/'),
    ],
    'disk:/LM2/PILATES 03/Release 11/MUSIC': [
      _file('a.mp3', 'disk:/LM2/PILATES 03/Release 11/MUSIC/a.mp3'),
    ],
    'disk:/LM2/BODYPUMP 100': [
      _dir('Lesson 1', 'disk:/LM2/BODYPUMP 100/Lesson 1/'),
      _file(
        'cover.jpg',
        'disk:/LM2/BODYPUMP 100/cover.jpg',
        preview: 'https://downloader.disk.yandex.ru/preview/pump-cover',
      ),
    ],
    'disk:/LM2/BODYPUMP 100/Lesson 1': [
      _file(
        'BODYPUMP 100 Masterclass.m4v',
        'disk:/LM2/BODYPUMP 100/Lesson 1/BODYPUMP 100 Masterclass.m4v',
        preview: 'https://downloader.disk.yandex.ru/preview/pump-master',
      ),
      _dir('MUSIC', 'disk:/LM2/BODYPUMP 100/Lesson 1/MUSIC/'),
    ],
    'disk:/LM2/BODYPUMP 100/Lesson 1/MUSIC': [
      _file('pump.mp3', 'disk:/LM2/BODYPUMP 100/Lesson 1/MUSIC/pump.mp3'),
    ],
    'disk:/LM2/BODYBALANCE 42': [
      _dir('Week 1', 'disk:/LM2/BODYBALANCE 42/Week 1/'),
    ],
    'disk:/LM2/BODYBALANCE 42/Week 1': [
      _file(
        'balance.mp4',
        'disk:/LM2/BODYBALANCE 42/Week 1/balance.mp4',
        preview: 'https://downloader.disk.yandex.ru/preview/balance-w1',
      ),
    ],
    'disk:/LM2/STRETCH': [
      _file(
        'stretch.m4v',
        'disk:/LM2/STRETCH/stretch.m4v',
        preview: 'https://downloader.disk.yandex.ru/preview/stretch',
      ),
    ],
  };
}

/// Mail: те же пути, но без видео-превью; плюс папка только на Mail.
Map<String, List<DiskResource>> mailCatalog() {
  DiskResource stripVideoPreview(DiskResource item) {
    final n = item.name.toLowerCase();
    final isImage = n.endsWith('.jpg') ||
        n.endsWith('.jpeg') ||
        n.endsWith('.png') ||
        n.endsWith('.webp');
    if (item.type == 'dir' || isImage) return item;
    return DiskResource(
      name: item.name,
      path: item.path,
      type: item.type,
      size: item.size,
      modified: item.modified,
    );
  }

  final mapped = <String, List<DiskResource>>{};
  yandexCatalog().forEach((path, items) {
    mapped[path] = items.map(stripVideoPreview).toList();
  });
  mapped['disk:/LM2'] = [
    ...mapped['disk:/LM2']!,
    _dir('MAIL ONLY 07', 'disk:/LM2/MAIL ONLY 07/'),
  ];
  mapped['disk:/LM2/MAIL ONLY 07'] = [
    _file(
      'cover.jpg',
      'disk:/LM2/MAIL ONLY 07/cover.jpg',
      preview: 'https://webdav.cloud.mail.ru/LM2/MAIL ONLY 07/cover.jpg',
    ),
    _file(
      'mail-only.m4v',
      'disk:/LM2/MAIL ONLY 07/mail-only.m4v',
    ),
  ];
  return mapped;
}

class CatalogWalkResult {
  CatalogWalkResult({
    required this.structureLines,
    required this.previewLines,
    required this.missingPreviews,
    required this.brokenPaths,
    required this.foldersVisited,
    required this.previewsLoaded,
  });

  final List<String> structureLines;
  final List<String> previewLines;
  final List<String> missingPreviews;
  final List<String> brokenPaths;
  final int foldersVisited;
  final int previewsLoaded;
}

Future<CatalogWalkResult> walkCatalog({
  required CloudStorageRepository repo,
  required Map<String, List<DiskResource>> lookupTree,
  String root = 'disk:/LM2/',
}) async {
  const browse = YandexDiscBrowseService();
  const resolver = FolderCoverResolver();
  const picker = FolderCoverPicker();
  final structureLines = <String>[];
  final previewLines = <String>[];
  final missingPreviews = <String>[];
  final brokenPaths = <String>[];
  var foldersVisited = 0;
  var previewsLoaded = 0;

  Future<List<DiskResource>> loadLevel(String path) async {
    final list = await repo.fetchFiles(path: path);
    final filtered = browse.filterFiles(
      list: list,
      currentPath: path.endsWith('/') ? path : '$path/',
      defaultPath: 'disk:/LM2/',
      baseFolder: 'LM2',
    );
    final enriched = await repo.enrichWithFolderCovers(
      files: filtered,
      currentPath: path,
    );
    return FolderNumberService.sortFoldersByNumberDesc(
      items: enriched,
      nameOf: (f) => f.name,
      isDirectory: (f) => f.type == 'dir',
    );
  }

  Future<FolderCoverResolution> resolveFolder(DiskResource folder) async {
    if (folder.preview != null && folder.preview!.isNotEmpty) {
      return FolderCoverResolution(url: folder.preview, source: 'listing');
    }
    if (CoverArtCache.isMusicFolderName(folder.name)) {
      return const FolderCoverResolution(source: 'music-id3');
    }
    final files = await repo.fetchFiles(path: folder.path);
    final childListings = <String, List<DiskResource>>{};
    final children = picker.childDirsToProbe(
      files,
      skipDir: CoverArtCache.isMusicFolderName,
    );
    for (final child in children) {
      try {
        childListings[child.path.endsWith('/')
            ? child.path.substring(0, child.path.length - 1)
            : child.path] = await repo.fetchFiles(path: child.path);
      } catch (_) {}
    }
    return resolver.resolve(
      files: files,
      childListings: childListings,
      imageUrlOf: (image) => image.preview ?? image.path,
    );
  }

  Future<void> visit(String path, {required int depth}) async {
    List<DiskResource> items;
    try {
      items = await loadLevel(path);
    } catch (e) {
      brokenPaths.add('$path → $e');
      structureLines.add('${'  ' * depth}ERROR $path: $e');
      return;
    }

    structureLines.add(
      '${'  ' * depth}$path  (${items.length} items)',
    );

    for (final item in items) {
      final indent = '  ' * (depth + 1);
      if (item.type == 'dir') {
        foldersVisited++;
        if (!item.path.startsWith('disk:/LM2')) {
          brokenPaths.add('bad path ${item.path}');
        }
        final cover = await resolveFolder(item);
        if (cover.hasImage) {
          previewsLoaded++;
          previewLines.add('$indent✓ ${item.name} ← ${cover.source} ${cover.url}');
        } else if (cover.source == 'music-id3') {
          previewLines.add('$indent○ ${item.name} ← MUSIC/ID3');
        } else {
          missingPreviews.add(item.path);
          previewLines.add('$indent✗ ${item.name} ← нет превью');
        }
        structureLines.add('$indent📁 ${item.name}  ${item.path}');
        await visit(item.path, depth: depth + 1);
      } else {
        final hasOwn = item.preview != null && item.preview!.isNotEmpty;
        final isAudio = CoverArtCache.isAudioFileName(item.name);
        if (hasOwn) {
          previewsLoaded++;
          previewLines.add('$indent✓ ${item.name} ← file ${item.preview}');
        } else if (isAudio) {
          previewLines.add('$indent○ ${item.name} ← audio/ID3');
        } else if (item.name.toLowerCase().endsWith('.jpg') ||
            item.name.toLowerCase().endsWith('.png')) {
          previewLines.add('$indent○ ${item.name} ← image file');
        } else {
          missingPreviews.add(item.path);
          previewLines.add('$indent✗ ${item.name} ← нет превью');
        }
        structureLines.add('$indent📄 ${item.name}');
      }
    }
  }

  await visit(root, depth: 0);
  return CatalogWalkResult(
    structureLines: structureLines,
    previewLines: previewLines,
    missingPreviews: missingPreviews,
    brokenPaths: brokenPaths,
    foldersVisited: foldersVisited,
    previewsLoaded: previewsLoaded,
  );
}

void printReport(String title, CatalogWalkResult result) {
  // ignore: avoid_print
  print('\n========== $title ==========');
  // ignore: avoid_print
  print('--- структура ---');
  for (final line in result.structureLines) {
    // ignore: avoid_print
    print(line);
  }
  // ignore: avoid_print
  print('--- превью ---');
  for (final line in result.previewLines) {
    // ignore: avoid_print
    print(line);
  }
  // ignore: avoid_print
  print(
    'Итого: folders=${result.foldersVisited} previews=${result.previewsLoaded} '
    'missing=${result.missingPreviews.length} broken=${result.brokenPaths.length}',
  );
  if (result.missingPreviews.isNotEmpty) {
    // ignore: avoid_print
    print('Без превью: ${result.missingPreviews.join(', ')}');
  }
  if (result.brokenPaths.isNotEmpty) {
    // ignore: avoid_print
    print('Сломанные пути: ${result.brokenPaths.join(', ')}');
  }
}

void main() {
  setUp(() {
    app.baseFolderYandex = 'LM2';
  });

  test('Auto: структура Яндекс + дополнение Mail, все папки открываются', () async {
    final yandex = CatalogProvider(
      type: CloudProviderType.yandex,
      tree: yandexCatalog(),
    );
    final mail = CatalogProvider(
      type: CloudProviderType.mailCloud,
      tree: mailCatalog(),
    );
    final repo = CloudStorageRepository(primary: yandex, fallback: mail);

    final root = await repo.fetchFiles(path: 'disk:/LM2/');
    final names = root.map((e) => e.name).toSet();
    expect(
      names,
      containsAll([
        'PILATES 03',
        'BODYPUMP 100',
        'BODYBALANCE 42',
        'STRETCH',
        'MAIL ONLY 07',
      ]),
    );
    expect(yandex.fetchedPaths, isNotEmpty);
    expect(mail.fetchedPaths, isNotEmpty);
    expect(repo.activeProvider, CloudProviderType.yandex);

    final pilates = await repo.fetchFiles(path: 'disk:/LM2/PILATES 03/');
    expect(pilates.map((e) => e.name), contains('Release 12'));
    expect(
      pilates.any((e) => e.path.startsWith('disk:/LM2/PILATES 03')),
      isTrue,
    );

    final leaf = await repo.fetchFiles(
      path: 'disk:/LM2/PILATES 03/Release 12/',
    );
    expect(leaf.map((e) => e.name), containsAll(['MUSIC', 'notes.pdf']));
    expect(
      leaf.firstWhere((e) => e.name.endsWith('.m4v')).preview,
      contains('yandex'),
    );
  });

  test('Auto: 404 Mail-only папки на Яндексе не ломает следующий листинг', () async {
    final yandex = CatalogProvider(
      type: CloudProviderType.yandex,
      tree: yandexCatalog(),
    );
    final mail = CatalogProvider(
      type: CloudProviderType.mailCloud,
      tree: mailCatalog(),
    );
    final repo = CloudStorageRepository(
      primary: yandex,
      fallback: mail,
      failoverCooldown: const Duration(minutes: 5),
    );

    final mailOnly = await repo.fetchFiles(path: 'disk:/LM2/MAIL ONLY 07/');
    expect(mailOnly.map((e) => e.name), contains('cover.jpg'));
    expect(repo.isPrimaryInCooldown, isFalse);

    yandex.fetchedPaths.clear();
    mail.fetchedPaths.clear();
    final pilates = await repo.fetchFiles(path: 'disk:/LM2/PILATES 03/');
    expect(pilates, isNotEmpty);
    expect(yandex.fetchedPaths, isNotEmpty);
    expect(repo.activeProvider, CloudProviderType.yandex);
    expect(repo.isPrimaryInCooldown, isFalse);
  });

  test('Mail href без LM2 мапится в канонический путь и открывается', () {
    const mapper = CloudPathMapper();
    final mapped = mapper.fromMailCloudPath(
      '/PILATES 03',
      isDirectory: true,
    );
    expect(mapped, 'disk:/LM2/PILATES 03/');
    expect(mapped.startsWith('disk:/LM2/'), isTrue);
  });

  test('обход каталога Auto: структура целая, превью папок и видео есть', () async {
    final yandex = CatalogProvider(
      type: CloudProviderType.yandex,
      tree: yandexCatalog(),
    );
    final mail = CatalogProvider(
      type: CloudProviderType.mailCloud,
      tree: mailCatalog(),
    );
    final repo = CloudStorageRepository(primary: yandex, fallback: mail);

    final result = await walkCatalog(
      repo: repo,
      lookupTree: yandexCatalog(),
    );
    printReport('AUTO CATALOG WALK', result);

    expect(result.brokenPaths, isEmpty, reason: result.brokenPaths.join('; '));
    expect(
      result.missingPreviews,
      isEmpty,
      reason: 'Не загрузились превью: ${result.missingPreviews.join(', ')}',
    );
    expect(result.foldersVisited, greaterThanOrEqualTo(8));
    expect(result.previewsLoaded, greaterThanOrEqualTo(8));
    expect(
      result.structureLines.any((l) => l.contains('PILATES 03')),
      isTrue,
    );
    expect(
      result.structureLines.any((l) => l.contains('MUSIC')),
      isTrue,
    );
    expect(
      result.previewLines.any((l) => l.contains('PILATES 03') && l.contains('✓')),
      isTrue,
    );
  });

  test('если Mail отвечает первым в merge — превью Яндекса сохраняются', () {
    const merger = CloudListingMerger();
    final yandex = yandexCatalog()['disk:/LM2/PILATES 03']!;
    final mail = mailCatalog()['disk:/LM2/PILATES 03']!;
    final merged = merger.merge([yandex, mail]);
    final master = merged.firstWhere((e) => e.name.contains('Masterclass'));
    expect(master.preview, contains('pilates-master'));
  });

  test('превью папки берётся из Masterclass, видео или cover.jpg', () {
    const resolver = FolderCoverResolver();
    final pilates = resolver.resolve(
      files: yandexCatalog()['disk:/LM2/PILATES 03']!,
      childListings: {
        'disk:/LM2/PILATES 03/Release 12':
            yandexCatalog()['disk:/LM2/PILATES 03/Release 12']!,
      },
    );
    expect(pilates.hasImage, isTrue);
    expect(pilates.url, contains('pilates-master'));

    final pump = resolver.resolve(
      files: yandexCatalog()['disk:/LM2/BODYPUMP 100']!,
    );
    expect(pump.hasImage, isTrue);
    expect(pump.url, contains('pump-cover'));

    final balance = resolver.resolve(
      files: yandexCatalog()['disk:/LM2/BODYBALANCE 42']!,
      childListings: {
        'disk:/LM2/BODYBALANCE 42/Week 1':
            yandexCatalog()['disk:/LM2/BODYBALANCE 42/Week 1']!,
      },
    );
    expect(balance.hasImage, isTrue);
    expect(balance.source, 'child');
    expect(balance.url, contains('balance-w1'));
  });

  test('Mail без видео-превью всё равно даёт обложку через cover.jpg', () {
    const resolver = FolderCoverResolver();
    final mailOnly = resolver.resolve(
      files: mailCatalog()['disk:/LM2/MAIL ONLY 07']!,
    );
    expect(mailOnly.hasImage, isTrue);
    expect(mailOnly.url, contains('cover.jpg'));
  });
}
