import 'dart:convert';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../../core/domain/models/disk_info.dart';
import '../../../../core/domain/models/disk_resource.dart';

enum YandexDiskApiErrorType {
  invalidUrl,
  requestFailed,
  invalidResponse,
  decodingError,
  unauthorized,
}

class YandexDiskApiError implements Exception {
  final YandexDiskApiErrorType type;
  final String? message;

  YandexDiskApiError(this.type, [this.message]);

  @override
  String toString() => 'YandexDiskApiError: $type ${message ?? ''}';
}

class YandexDiskAPI {
  static final YandexDiskAPI shared = YandexDiskAPI._();
  static const _baseUrl = 'https://cloud-api.yandex.net/v1/disk';
  String? _token;

  YandexDiskAPI._();

  void configure(String token) {
    _token = token;
  }

  Map<String, String> _headers() {
    if (_token == null || _token!.isEmpty) {
      throw YandexDiskApiError(YandexDiskApiErrorType.unauthorized);
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'OAuth $_token',
    };
  }

  Future<DiskInfo> fetchDiskInfo() async {
    final uri = Uri.parse(_baseUrl);
    final response = await http.get(uri, headers: _headers());

    if (response.statusCode < 200 || response.statusCode > 299) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.invalidResponse,
        'Status code: ${response.statusCode}',
      );
    }

    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      return DiskInfo.fromJson(data);
    } catch (e) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.decodingError,
        e.toString(),
      );
    }
  }

  Future<String?> findAlbumArt(String trackName, String currentPath) async {
    try {
      final possibleNames = [
        'cover.jpg',
        'cover.png',
        'folder.jpg',
        'album.jpg',
        'artwork.jpg',
        'thumb.jpg',
        trackName.toLowerCase().replaceAll('.mp3', '.jpg'),
        trackName.toLowerCase().replaceAll('.mp3', '.png'),
        trackName.toLowerCase().replaceAll('.m4a', '.jpg'),
        trackName.toLowerCase().replaceAll('.m4a', '.png'),
      ];

      final files = await fetchFiles(path: currentPath);

      for (final coverName in possibleNames) {
        final coverFile = files.firstWhere(
          (file) => file.name.toLowerCase() == coverName.toLowerCase(),
          orElse: () => DiskResource.empty(), // Теперь этот метод существует
        );

        if (coverFile.path.isNotEmpty && coverFile.type != 'dir') {
          final coverUrl = await getDownloadUrl(path: coverFile.path);
          return coverUrl.toString();
        }
      }
    } catch (e) {
      debugPrint('Ошибка поиска обложки: $e');
    }
    return null;
  }

  Future<List<DiskResource>> fetchFiles({String path = 'disk:/'}) async {
    final uri = Uri.parse(
      '$_baseUrl/resources',
    ).replace(queryParameters: {'path': path, 'limit': '100'});
    final response = await http.get(uri, headers: _headers());

    if (response.statusCode < 200 || response.statusCode > 299) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.invalidResponse,
        'Status code: ${response.statusCode}',
      );
    }

    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final embedded = data['_embedded'] ?? {};
      final items = embedded['items'] as List<dynamic>? ?? [];
      return items.map((item) => DiskResource.fromJson(item)).toList();
    } catch (e) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.decodingError,
        e.toString(),
      );
    }
  }

  Future<Uri> getDirectVideoUrl({required String path}) async {
    // Для видео используем тот же метод, что и для скачивания
    return await getDownloadUrl(path: path);
  }

  Future<Uri> getDownloadUrl({required String path}) async {
    final uri = Uri.parse(
      '$_baseUrl/resources/download',
    ).replace(queryParameters: {'path': path});
    final response = await http.get(uri, headers: _headers());
    if (response.statusCode < 200 || response.statusCode > 299) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.invalidResponse,
        'Status code: ${response.statusCode}',
      );
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final href = data['href'] as String?;
      if (href == null || href.isEmpty) {
        throw YandexDiskApiError(
          YandexDiskApiErrorType.invalidResponse,
          'Empty href',
        );
      }
      return Uri.parse(href);
    } catch (e) {
      throw YandexDiskApiError(
        YandexDiskApiErrorType.decodingError,
        e.toString(),
      );
    }
  }
}
