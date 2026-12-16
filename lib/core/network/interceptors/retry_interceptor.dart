import 'package:dio/dio.dart';

class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.dio,
    this.maxRetries = 2,
  });

  final Dio dio;
  final int maxRetries;

  static const _retryable = {
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
    DioExceptionType.connectionError,
  };

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final attempt = (err.requestOptions.extra['retry_attempt'] as int?) ?? 0;
    final status = err.response?.statusCode ?? 0;
    final retriableStatus = status == 429 || status >= 500;
    final canRetry = attempt < maxRetries &&
        (_retryable.contains(err.type) || retriableStatus);
    if (!canRetry) {
      handler.next(err);
      return;
    }
    err.requestOptions.extra['retry_attempt'] = attempt + 1;
    await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    try {
      final response = await dio.fetch<dynamic>(err.requestOptions);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
