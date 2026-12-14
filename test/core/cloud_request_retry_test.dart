import 'dart:async';

import 'package:fitplayer_flutter/core/domain/services/cloud_request_retry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isTransient: 429 и timeout', () {
    expect(
      CloudRequestRetry.isTransient(
        Exception('Status code: 429'),
      ),
      isTrue,
    );
    expect(
      CloudRequestRetry.isTransient(TimeoutException('x')),
      isTrue,
    );
    expect(
      CloudRequestRetry.isTransient(Exception('Status code: 401')),
      isFalse,
    );
    expect(
      CloudRequestRetry.isNotFound(Exception('Status code: 404')),
      isTrue,
    );
    expect(
      CloudRequestRetry.isOutage(Exception('Status code: 404')),
      isFalse,
    );
  });

  test('run повторяет и затем отдаёт успех', () async {
    var calls = 0;
    final value = await CloudRequestRetry.run(
      attempts: 3,
      initialDelay: Duration.zero,
      action: () async {
        calls++;
        if (calls < 3) {
          throw Exception('Status code: 429');
        }
        return 42;
      },
    );
    expect(value, 42);
    expect(calls, 3);
  });

  test('run не ретраит 401', () async {
    var calls = 0;
    await expectLater(
      CloudRequestRetry.run(
        attempts: 4,
        initialDelay: Duration.zero,
        action: () async {
          calls++;
          throw Exception('Status code: 401');
        },
      ),
      throwsA(isA<Exception>()),
    );
    expect(calls, 1);
  });
}
