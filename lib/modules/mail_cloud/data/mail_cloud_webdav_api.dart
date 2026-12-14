import 'dart:convert';

import 'package:fitplayer_flutter/core/domain/models/disk_info.dart';
import 'package:fitplayer_flutter/core/domain/services/cloud_request_retry.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_config.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/models/mail_cloud_enums.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/models/mail_cloud_exception.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/models/mail_cloud_item.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/domain/services/mail_cloud_browse_service.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

class MailCloudWebDavApi {
  static const _propfindListBody =
      '<?xml version="1.0" encoding="utf-8"?>'
      '<d:propfind xmlns:d="DAV:">'
      '<d:prop>'
      '<d:displayname/>'
      '<d:resourcetype/>'
      '<d:getcontentlength/>'
      '<d:getlastmodified/>'
      '</d:prop>'
      '</d:propfind>';

  static const _propfindQuotaBody =
      '<?xml version="1.0" encoding="utf-8"?>'
      '<d:propfind xmlns:d="DAV:">'
      '<d:prop>'
      '<d:quota-used-bytes/>'
      '<d:quota-available-bytes/>'
      '</d:prop>'
      '</d:propfind>';

  static const _imageExt = ['.jpg', '.jpeg', '.png', '.webp'];

  final http.Client _client;
  final MailCloudBrowseService _browse;

  MailCloudWebDavApi({
    http.Client? client,
    MailCloudBrowseService? browse,
  })  : _client = client ?? http.Client(),
        _browse = browse ?? const MailCloudBrowseService();

  bool get isConfigured => MailCloudConfig.isConfigured;

  Map<String, String> get authHeaders {
    if (!MailCloudConfig.isConfigured) {
      throw const MailCloudException(
        MailCloudErrorType.notConfigured,
        message: 'Не заданы email и пароль приложения в MailCloudConfig',
      );
    }
    final raw = '${MailCloudConfig.email}:${MailCloudConfig.appPassword}';
    final encoded = base64Encode(utf8.encode(raw));
    return {'Authorization': 'Basic $encoded'};
  }

  Uri buildFileUri(String path) {
    final normalized = _browse.normalizePath(path);
    return Uri.https(MailCloudConfig.webDavHost, normalized);
  }

  Future<DiskInfo> fetchDiskInfo() async {
    final xml = await _propfind(
      path: MailCloudConfig.rootPath,
      depth: '0',
      body: _propfindQuotaBody,
    );
    final used = _parseIntTag(xml, 'quota-used-bytes') ?? 0;
    final available = _parseIntTag(xml, 'quota-available-bytes') ?? 0;
    return DiskInfo(
      trashSize: 0,
      totalSpace: used + available,
      usedSpace: used,
      systemFolders: SystemFolders(applications: '', downloads: ''),
    );
  }

  Future<List<MailCloudItem>> listDirectory(String path) async {
    final normalizedDir = _browse.normalizePath(path);
    final requestPath = normalizedDir == '/' ? '/' : '$normalizedDir/';
    final xml = await _propfind(
      path: requestPath,
      depth: '1',
      body: _propfindListBody,
    );

    final items = <MailCloudItem>[];
    for (final response in _findByLocalName(xml, 'response')) {
      final href = _firstTextByLocalName(response, 'href', trim: false);
      if (href == null || href.isEmpty) continue;

      var itemPath = _decodeHrefPath(href);
      if (itemPath == normalizedDir) continue;
      final underDir = normalizedDir == '/'
          ? itemPath.length > 1
          : itemPath.startsWith('$normalizedDir/');
      if (!underDir) {
        final leaf = _browse.fileName(itemPath);
        if (itemPath != '/$leaf' && itemPath.contains('/')) continue;
        itemPath =
            normalizedDir == '/' ? '/$leaf' : '$normalizedDir/$leaf';
      }

      final prop = _findFirstByLocalName(response, 'prop');
      final resourceType =
          prop != null ? _findFirstByLocalName(prop, 'resourcetype') : null;
      final isDir = resourceType != null &&
          _findFirstByLocalName(resourceType, 'collection') != null;

      final displayName =
          prop != null
              ? _firstTextByLocalName(prop, 'displayname', trim: false)
              : null;
      final name = (displayName != null && displayName.trim().isNotEmpty)
          ? displayName
          : _browse.fileName(itemPath);

      final size = prop != null ? _parseIntTag(prop, 'getcontentlength') : null;
      final lastModifiedRaw =
          prop != null ? _firstTextByLocalName(prop, 'getlastmodified') : null;
      final modified = _parseHttpDate(lastModifiedRaw);

      final lowerName = name.toLowerCase();
      final previewUrl = (!isDir && _imageExt.any(lowerName.endsWith))
          ? buildFileUri(itemPath).toString()
          : null;

      items.add(
        MailCloudItem(
          name: name,
          path: itemPath,
          isDir: isDir,
          size: isDir ? 0 : (size ?? 0),
          modified: modified,
          previewUrl: previewUrl,
        ),
      );
    }
    return items;
  }

  Future<XmlDocument> _propfind({
    required String path,
    required String depth,
    required String body,
  }) {
    return CloudRequestRetry.run(
      action: () async {
        final uri = Uri.https(MailCloudConfig.webDavHost, path);
        final request = http.Request('PROPFIND', uri)
          ..headers.addAll({
            ...authHeaders,
            'Depth': depth,
            'Content-Type': 'application/xml; charset=utf-8',
          })
          ..body = body;

        final http.Response response;
        try {
          final streamed = await _client
              .send(request)
              .timeout(MailCloudConfig.requestTimeout);
          response = await http.Response.fromStream(streamed)
              .timeout(MailCloudConfig.requestTimeout);
        } catch (e) {
          throw MailCloudException.network(e);
        }

        if (response.statusCode == 429 || response.statusCode >= 500) {
          throw MailCloudException.fromStatusCode(
            response.statusCode,
            'PROPFIND $path',
          );
        }
        if (response.statusCode != 207 &&
            (response.statusCode < 200 || response.statusCode > 299)) {
          throw MailCloudException.fromStatusCode(
            response.statusCode,
            'PROPFIND $path',
          );
        }

        try {
          return XmlDocument.parse(utf8.decode(response.bodyBytes));
        } catch (e) {
          throw MailCloudException(
            MailCloudErrorType.decodingError,
            message: 'Некорректный XML WebDAV: $e',
          );
        }
      },
    );
  }

  String _decodeHrefPath(String rawHref) {
    var pathOnly = rawHref;
    if (rawHref.startsWith('http://') || rawHref.startsWith('https://')) {
      pathOnly = Uri.tryParse(rawHref)?.path ?? rawHref;
    }
    String decoded;
    try {
      decoded = Uri.decodeComponent(pathOnly);
    } catch (_) {
      decoded = pathOnly;
    }
    return _browse.normalizePath(decoded);
  }

  Iterable<XmlElement> _findByLocalName(XmlNode root, String localName) {
    final target = localName.toLowerCase();
    return root.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local.toLowerCase() == target);
  }

  XmlElement? _findFirstByLocalName(XmlNode root, String localName) {
    for (final el in _findByLocalName(root, localName)) {
      return el;
    }
    return null;
  }

  String? _firstTextByLocalName(
    XmlNode root,
    String localName, {
    bool trim = true,
  }) {
    final el = _findFirstByLocalName(root, localName);
    if (el == null) return null;
    final text = trim ? el.innerText.trim() : el.innerText;
    return text.isEmpty ? null : text;
  }

  int? _parseIntTag(XmlNode root, String localName) {
    final text = _firstTextByLocalName(root, localName);
    return text == null ? null : int.tryParse(text);
  }

  DateTime _parseHttpDate(String? raw) {
    return parseWebDavDate(raw);
  }
}

DateTime parseWebDavDate(String? raw) {
  if (raw == null || raw.isEmpty) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  final iso = DateTime.tryParse(raw);
  if (iso != null) return iso.toUtc();

  final match = RegExp(
    r'^\w{3}, (\d{2}) (\w{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) GMT$',
    caseSensitive: false,
  ).firstMatch(raw.trim());
  if (match == null) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  const months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
  final month = months[match.group(2)!.toLowerCase()];
  if (month == null) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  return DateTime.utc(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6)!),
  );
}
