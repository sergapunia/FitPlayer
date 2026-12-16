import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/modules/payment/domain/repository/payment_api_repo.dart';
import 'package:flutter_test/flutter_test.dart';

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.body, {this.status = 200});

  final String body;
  final int status;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  test('fetchPremiumItems читает items из Dio', () async {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'http://example.test',
        validateStatus: (status) => status != null && status < 600,
      ),
    );
    dio.httpClientAdapter = _JsonAdapter(
      '{"items":[{"id":"a","name":"1 Месяц","amount":30000,"durationDays":30}]}',
    );
    final repo = PaymentApiRepo(dio: dio);

    final items = await repo.fetchPremiumItems();

    expect(items, hasLength(1));
    expect(items.first.amount, 30000);
    expect(items.first.durationDays, 30);
  });
}
