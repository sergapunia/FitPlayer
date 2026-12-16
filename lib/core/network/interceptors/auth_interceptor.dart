import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/network/token_provider.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.tokenProvider});

  final TokenProvider tokenProvider;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers.putIfAbsent('Accept', () => 'application/json');
    options.headers.putIfAbsent('X-FitPlayer-App-Key', () => ApiConfig.appApiKey);
    final token = await tokenProvider.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
