import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/network/firebase_token_provider.dart';
import 'package:fitplayer_flutter/core/network/interceptors/auth_interceptor.dart';
import 'package:fitplayer_flutter/core/network/interceptors/logging_interceptor.dart';
import 'package:fitplayer_flutter/core/network/interceptors/refresh_token_interceptor.dart';
import 'package:fitplayer_flutter/core/network/interceptors/retry_interceptor.dart';
import 'package:fitplayer_flutter/core/network/token_provider.dart';

class AppDioFactory {
  AppDioFactory({TokenProvider? tokenProvider})
      : _tokenProvider = tokenProvider ?? FirebaseTokenProvider() {
    backend = _create(baseUrl: ApiConfig.baseUrl, withAuth: true);
    publicClient = _create(withAuth: false);
  }

  final TokenProvider _tokenProvider;
  late final Dio backend;
  late final Dio publicClient;

  static AppDioFactory? _instance;

  static AppDioFactory get instance => _instance ??= AppDioFactory();

  static AppDioFactory setInstance(AppDioFactory factory) {
    _instance = factory;
    return factory;
  }

  Dio _create({
    String? baseUrl,
    required bool withAuth,
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: baseUrl ?? '',
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: const {'Accept': 'application/json'},
        validateStatus: (status) => status != null && status < 600,
      ),
    );
    if (withAuth) {
      dio.interceptors.add(AuthInterceptor(tokenProvider: _tokenProvider));
      dio.interceptors.add(
        RefreshTokenInterceptor(dio: dio, tokenProvider: _tokenProvider),
      );
    }
    dio.interceptors.add(RetryInterceptor(dio: dio));
    dio.interceptors.add(LoggingInterceptor());
    return dio;
  }
}
