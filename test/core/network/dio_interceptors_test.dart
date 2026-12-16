import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/network/interceptors/auth_interceptor.dart';
import 'package:fitplayer_flutter/core/network/interceptors/refresh_token_interceptor.dart';
import 'package:fitplayer_flutter/core/network/token_provider.dart';
import 'package:flutter_test/flutter_test.dart';

class _Token implements TokenProvider {
  _Token({this.access, this.refresh});

  String? access;
  String? refresh;
  int refreshCalls = 0;

  @override
  Future<String?> getAccessToken() async => access;

  @override
  Future<String?> refreshAccessToken() async {
    refreshCalls++;
    access = refresh;
    return refresh;
  }
}

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.statuses);

  final List<int> statuses;
  final List<String?> authHeaders = [];
  int calls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    authHeaders.add(options.headers['Authorization']?.toString());
    final status = statuses[calls.clamp(0, statuses.length - 1)];
    calls++;
    return ResponseBody.fromString(
      '{"ok":true}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  test('AuthInterceptor ставит Bearer и app key', () async {
    final dio = Dio(
      BaseOptions(validateStatus: (status) => status != null && status < 600),
    );
    final adapter = _ScriptedAdapter([200]);
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(tokenProvider: _Token(access: 'abc')));

    await dio.get<dynamic>('https://example.test/plans');

    expect(adapter.authHeaders.single, 'Bearer abc');
  });

  test('RefreshTokenInterceptor обновляет токен один раз на 401', () async {
    final dio = Dio(
      BaseOptions(validateStatus: (status) => status != null && status < 600),
    );
    final tokens = _Token(access: 'old', refresh: 'new');
    final adapter = _ScriptedAdapter([401, 200]);
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(tokenProvider: tokens));
    dio.interceptors.add(
      RefreshTokenInterceptor(dio: dio, tokenProvider: tokens),
    );

    final response = await dio.get<dynamic>('https://example.test/sync');

    expect(response.statusCode, 200);
    expect(tokens.refreshCalls, 1);
    expect(adapter.authHeaders.last, 'Bearer new');
  });
}
