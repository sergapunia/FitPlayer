import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/network/token_provider.dart';

class RefreshTokenInterceptor extends Interceptor {
  RefreshTokenInterceptor({
    required this.dio,
    required this.tokenProvider,
  });

  final Dio dio;
  final TokenProvider tokenProvider;

  Completer<String?>? _refreshLock;

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (response.statusCode != 401) {
      handler.next(response);
      return;
    }
    final retried = await _retry(response.requestOptions);
    if (retried == null) {
      handler.next(response);
      return;
    }
    handler.resolve(retried);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }
    try {
      final retried = await _retry(err.requestOptions);
      if (retried == null) {
        handler.next(err);
        return;
      }
      handler.resolve(retried);
    } catch (_) {
      handler.next(err);
    }
  }

  Future<Response<dynamic>?> _retry(RequestOptions request) async {
    if (request.extra['auth_retried'] == true) return null;
    final token = await _refresh();
    if (token == null || token.isEmpty) return null;
    request.headers['Authorization'] = 'Bearer $token';
    request.extra['auth_retried'] = true;
    return dio.fetch<dynamic>(request);
  }

  Future<String?> _refresh() async {
    final inFlight = _refreshLock;
    if (inFlight != null) return inFlight.future;
    final lock = Completer<String?>();
    _refreshLock = lock;
    try {
      final token = await tokenProvider.refreshAccessToken();
      lock.complete(token);
      return token;
    } catch (e) {
      lock.completeError(e);
      rethrow;
    } finally {
      _refreshLock = null;
    }
  }
}
