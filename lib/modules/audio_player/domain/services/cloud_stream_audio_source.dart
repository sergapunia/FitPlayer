// ignore_for_file: experimental_member_use
import 'dart:async';

import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

/// Href Яндекса берётся в момент чтения, а не заранее на всю очередь.
class CloudStreamAudioSource extends StreamAudioSource {
  CloudStreamAudioSource({
    required this.canonicalPath,
    super.tag,
  });

  final String canonicalPath;

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final url = await CloudStorageRepository.shared.getDirectVideoUrl(
      path: canonicalPath,
    );
    final client = http.Client();
    final request = http.Request('GET', url);
    final auth = CloudStorageRepository.shared.authHeadersForUrl(url.toString());
    if (auth != null) request.headers.addAll(auth);
    if (start != null || end != null) {
      final rangeEnd = end == null ? '' : '${end - 1}';
      request.headers['Range'] = 'bytes=${start ?? 0}-$rangeEnd';
    }

    http.StreamedResponse response;
    try {
      response = await client.send(request);
    } catch (_) {
      client.close();
      rethrow;
    }

    if (response.statusCode < 200 || response.statusCode > 299) {
      client.close();
      throw Exception('Audio fetch failed: ${response.statusCode}');
    }

    final contentType =
        response.headers['content-type'] ?? 'audio/mpeg';
    final contentLength = response.contentLength;
    final offset = start ?? 0;
    final sourceLength = _sourceLengthFrom(
      response.headers['content-range'],
      contentLength,
      offset,
    );

    void closeClient() {
      client.close();
    }

    final controller = StreamController<List<int>>(
      onCancel: closeClient,
    );
    response.stream.listen(
      controller.add,
      onError: (Object error, StackTrace stack) {
        if (!controller.isClosed) {
          controller.addError(error, stack);
        }
        closeClient();
      },
      onDone: () {
        if (!controller.isClosed) {
          unawaited(controller.close());
        }
        closeClient();
      },
      cancelOnError: true,
    );

    return StreamAudioResponse(
      rangeRequestsSupported: true,
      sourceLength: sourceLength,
      contentLength: contentLength,
      offset: offset,
      stream: controller.stream,
      contentType: contentType.split(';').first,
    );
  }

  int? _sourceLengthFrom(
    String? contentRange,
    int? contentLength,
    int offset,
  ) {
    if (contentRange != null && contentRange.contains('/')) {
      final total = contentRange.split('/').last.trim();
      return int.tryParse(total);
    }
    if (offset == 0 && contentLength != null && contentLength > 0) {
      return contentLength;
    }
    return null;
  }
}
