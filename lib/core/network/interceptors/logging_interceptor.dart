import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';

class LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['__started_at'] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final started = response.requestOptions.extra['__started_at'] as int?;
    final ms = started == null
        ? 0
        : DateTime.now().millisecondsSinceEpoch - started;
    appLog(
      '${response.requestOptions.method} ${response.requestOptions.uri} '
      '→ ${response.statusCode} (${ms}ms)',
      name: 'http.dio',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    appLog(
      '${err.requestOptions.method} ${err.requestOptions.uri} '
      'failed: ${err.message}',
      name: 'http.dio',
      level: 'error',
      error: err,
    );
    handler.next(err);
  }
}
