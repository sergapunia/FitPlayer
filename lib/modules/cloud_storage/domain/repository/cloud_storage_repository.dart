import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/cloud_request_retry.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/data/mail_cloud_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/data/yandex_cloud_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_provider.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_listing_merger.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:flutter/foundation.dart';

class CloudStorageRepository {
  static final CloudStorageRepository shared = CloudStorageRepository();

  final CloudStorageProvider _primary;
  final CloudStorageProvider _fallback;
  final YandexCloudProvider? _yandexAuth;
  final MailCloudProvider? _mailAuth;
  final CloudPathMapper _mapper;
  final CloudListingMerger _listingMerger;

  final Duration failoverCooldown;

  CloudProviderType _activeProvider = CloudProviderType.yandex;
  DateTime? _primaryFailedAt;

  CloudProviderType? _forcedProvider;

  final ValueNotifier<CloudProviderType> activeProviderNotifier =
      ValueNotifier(CloudProviderType.yandex);

  factory CloudStorageRepository({
    CloudStorageProvider? primary,
    CloudStorageProvider? fallback,
    CloudPathMapper? mapper,
    CloudListingMerger? listingMerger,
    Duration failoverCooldown = const Duration(minutes: 2),
  }) {
    final resolvedPrimary = primary ?? YandexCloudProvider();
    final resolvedFallback = fallback ?? MailCloudProvider();
    return CloudStorageRepository._raw(
      primary: resolvedPrimary,
      fallback: resolvedFallback,
      yandexAuth:
          resolvedPrimary is YandexCloudProvider ? resolvedPrimary : null,
      mailAuth:
          resolvedFallback is MailCloudProvider ? resolvedFallback : null,
      mapper: mapper ?? const CloudPathMapper(),
      listingMerger: listingMerger ?? const CloudListingMerger(),
      failoverCooldown: failoverCooldown,
    );
  }

  CloudStorageRepository._raw({
    required CloudStorageProvider primary,
    required CloudStorageProvider fallback,
    required YandexCloudProvider? yandexAuth,
    required MailCloudProvider? mailAuth,
    required CloudPathMapper mapper,
    required CloudListingMerger listingMerger,
    required this.failoverCooldown,
  })  : _primary = primary,
        _fallback = fallback,
        _yandexAuth = yandexAuth,
        _mailAuth = mailAuth,
        _mapper = mapper,
        _listingMerger = listingMerger;

  CloudProviderType get activeProvider => _activeProvider;

  CloudProviderType? get forcedProvider => _forcedProvider;

  bool get isAutoMode => _forcedProvider == null;

  bool get isUsingFallback => _activeProvider == CloudProviderType.mailCloud;

  bool get isPrimaryInCooldown {
    final failedAt = _primaryFailedAt;
    if (failedAt == null) return false;
    return DateTime.now().difference(failedAt) < failoverCooldown;
  }

  void configureYandex(String token) => _yandexAuth?.configure(token);

  void setForcedProvider(CloudProviderType? provider) {
    _forcedProvider = provider;
    _primaryFailedAt = null;
    if (provider != null) {
      _setActiveProvider(provider);
      log('Cloud storage forced to ${provider.displayName}', name: 'cloud');
    } else {
      _setActiveProvider(CloudProviderType.yandex);
      log('Cloud storage mode: Auto', name: 'cloud');
    }
  }

  CloudProviderType? cycleForcedProvider() {
    final next = switch (_forcedProvider) {
      null => CloudProviderType.yandex,
      CloudProviderType.yandex => CloudProviderType.mailCloud,
      CloudProviderType.mailCloud => null,
    };
    setForcedProvider(next);
    return next;
  }

  void resetFailover() {
    _primaryFailedAt = null;
    if (_forcedProvider == null) {
      _setActiveProvider(CloudProviderType.yandex);
    }
  }

  Map<String, String>? authHeadersForUrl(String url) {
    if (_mapper.isMailCloudUrl(url)) {
      return _mailAuth?.authHeaders;
    }
    return null;
  }

  Map<String, String>? previewHeadersForUrl(String url) {
    if (_mapper.isYandexUrl(url)) {
      return _yandexAuth?.previewHeaders;
    }
    if (_mapper.isMailCloudUrl(url)) {
      return _mailAuth?.authHeaders;
    }
    return null;
  }

  Future<DiskInfo> fetchDiskInfo() {
    return _executeWithFailover(
      operationName: 'fetchDiskInfo',
      action: (p) => p.fetchDiskInfo(),
    );
  }

  Future<List<DiskResource>> fetchFiles({
    required String path,
    bool complementary = true,
  }) {
    if (!complementary || _forcedProvider != null) {
      return _executeWithFailover(
        operationName: 'fetchFiles($path)',
        action: (p) => p.fetchFiles(canonicalPath: path),
      );
    }
    return _fetchFilesComplementary(path: path);
  }

  Future<List<DiskResource>> _fetchFilesComplementary({
    required String path,
  }) async {
    final providers = await _providersForListing();
    if (providers.isEmpty) {
      return _primary.fetchFiles(canonicalPath: path);
    }
    if (providers.length == 1) {
      final only = providers.first;
      final files = await only.fetchFiles(canonicalPath: path);
      _onProviderSuccess(only.type);
      return files;
    }

    final listings = <List<DiskResource>>[];
    Object? firstError;
    StackTrace? firstStack;
    CloudProviderType? structureProvider;

    for (final provider in providers) {
      try {
        final files = await provider.fetchFiles(canonicalPath: path);
        listings.add(files);
        structureProvider ??= provider.type;
        log(
          '${provider.type.displayName}: ${files.length} items at $path',
          name: 'cloud',
        );
      } catch (e, st) {
        firstError ??= e;
        firstStack ??= st;
        if (CloudRequestRetry.isNotFound(e)) {
          log(
            '${provider.type.displayName}: path not found at $path',
            name: 'cloud',
          );
        } else {
          _onProviderFailure(provider.type, 'fetchFiles($path)', e);
        }
      }
    }

    if (listings.isEmpty) {
      Error.throwWithStackTrace(firstError!, firstStack!);
    }

    final merged = _listingMerger.merge(listings);
    if (structureProvider != null) {
      _onProviderSuccess(structureProvider);
    }
    log(
      'Merged listing at $path: ${merged.length} items '
      'from ${listings.length} providers '
      '(structure: ${structureProvider?.displayName})',
      name: 'cloud',
    );
    return merged;
  }

  Future<List<CloudStorageProvider>> _providersForListing() async {
    final forced = _forcedProvider;
    if (forced != null) {
      return [_providerOf(forced)];
    }

    final list = <CloudStorageProvider>[];
    if (await _primary.isAvailable()) list.add(_primary);
    if (await _fallback.isAvailable()) list.add(_fallback);
    return list;
  }

  Future<Uri> getDownloadUrl({required String path}) {
    return _executeWithFailover(
      operationName: 'getDownloadUrl($path)',
      action: (p) => p.getDownloadUrl(canonicalPath: path),
    );
  }

  Future<Uri> getDirectVideoUrl({required String path}) {
    return _executeWithFailover(
      operationName: 'getDirectVideoUrl($path)',
      action: (p) => p.getDirectVideoUrl(canonicalPath: path),
    );
  }

  Future<String?> findAlbumArt(String trackName, String currentPath) {
    return _executeWithFailover(
      operationName: 'findAlbumArt($currentPath)',
      action: (p) => p.findAlbumArt(trackName, currentPath),
    );
  }

  Future<List<DiskResource>> enrichWithFolderCovers({
    required List<DiskResource> files,
    required String currentPath,
  }) async {
    final providers = await _providersForListing();
    if (providers.isEmpty) {
      return _primary.enrichWithFolderCovers(
        files: files,
        canonicalPath: currentPath,
      );
    }

    var result = files;
    for (final provider in providers) {
      try {
        result = await provider.enrichWithFolderCovers(
          files: result,
          canonicalPath: currentPath,
        );
      } catch (e) {
        _onProviderFailure(
          provider.type,
          'enrichWithFolderCovers($currentPath)',
          e,
        );
      }
    }
    return result;
  }

  void invalidateListCache([String? path]) {
    _primary.invalidateListCache(path);
    _fallback.invalidateListCache(path);
  }

  CloudStorageProvider _providerOf(CloudProviderType type) {
    return type == CloudProviderType.yandex ? _primary : _fallback;
  }

  Future<T> _executeWithFailover<T>({
    required String operationName,
    required Future<T> Function(CloudStorageProvider provider) action,
  }) async {
    final providers = await _orderedProviders();
    if (providers.isEmpty) {
      return action(_primary);
    }

    Object? firstError;
    StackTrace? firstStack;

    for (var i = 0; i < providers.length; i++) {
      final provider = providers[i];
      try {
        final result = await action(provider);
        _onProviderSuccess(provider.type);
        return result;
      } catch (e, st) {
        firstError ??= e;
        firstStack ??= st;
        if (CloudRequestRetry.isNotFound(e)) {
          log(
            '${provider.type.displayName}: not found on $operationName',
            name: 'cloud',
          );
        } else {
          _onProviderFailure(provider.type, operationName, e);
        }
      }
    }

    Error.throwWithStackTrace(firstError!, firstStack!);
  }

  Future<List<CloudStorageProvider>> _orderedProviders() async {
    final forced = _forcedProvider;
    if (forced != null) {
      return [_providerOf(forced)];
    }

    // Auto: всегда Яндекс, затем Mail. 404 на одном диске — не повод
    // уходить в Mail-first: иначе пропадают превью и структура.
    final primaryReady = await _primary.isAvailable();
    final fallbackReady = await _fallback.isAvailable();
    final list = <CloudStorageProvider>[];
    if (primaryReady) list.add(_primary);
    if (fallbackReady) list.add(_fallback);
    return list;
  }

  void _onProviderSuccess(CloudProviderType type) {
    if (_activeProvider != type) {
      log(
        'Cloud storage switched to ${type.displayName}',
        name: 'cloud',
      );
    }
    _setActiveProvider(type);
    if (type == CloudProviderType.yandex && _forcedProvider == null) {
      _primaryFailedAt = null;
    }
  }

  void _setActiveProvider(CloudProviderType type) {
    _activeProvider = type;
    if (activeProviderNotifier.value != type) {
      activeProviderNotifier.value = type;
    }
  }

  void _onProviderFailure(
    CloudProviderType type,
    String operationName,
    Object error,
  ) {
    log(
      'Cloud provider ${type.displayName} failed on $operationName: $error',
      name: 'cloud',
    );
    if (type == CloudProviderType.yandex &&
        _forcedProvider == null &&
        CloudRequestRetry.isOutage(error)) {
      _primaryFailedAt = DateTime.now();
    }
  }
}
