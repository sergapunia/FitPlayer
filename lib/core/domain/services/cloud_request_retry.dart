import 'dart:async';
import 'dart:io';

/// Повтор сетевых запросов к облакам при 429/5xx/таймауте.
class CloudRequestRetry {
  static const int defaultAttempts = 4;
  static const Duration defaultDelay = Duration(milliseconds: 400);

  static Future<T> run<T>({
    required Future<T> Function() action,
    int attempts = defaultAttempts,
    Duration initialDelay = defaultDelay,
    bool Function(Object error)? retryIf,
  }) async {
    final shouldRetry = retryIf ?? isTransient;
    Object? lastError;
    StackTrace? lastStack;
    final total = attempts < 1 ? 1 : attempts;
    for (var i = 0; i < total; i++) {
      try {
        return await action();
      } catch (e, st) {
        lastError = e;
        lastStack = st;
        final canRetry = i < total - 1 && shouldRetry(e);
        if (!canRetry) {
          Error.throwWithStackTrace(e, st);
        }
        await Future<void>.delayed(delayFor(i, e, initialDelay));
      }
    }
    Error.throwWithStackTrace(lastError!, lastStack!);
  }

  static bool isTransient(Object error) {
    if (error is TimeoutException) return true;
    if (error is SocketException) return true;
    if (error is HttpException) return true;
    final status = statusCodeOf(error);
    if (status != null && (status == 429 || status >= 500)) return true;
    final text = error.toString().toLowerCase();
    return text.contains('timeout') ||
        text.contains('timed out') ||
        text.contains('connection reset') ||
        text.contains('connection closed') ||
        text.contains('connection refused') ||
        text.contains('failed host lookup') ||
        text.contains('429') ||
        text.contains('rate limit') ||
        text.contains('502') ||
        text.contains('503') ||
        text.contains('504');
  }

  static Duration delayFor(
    int attempt,
    Object error, [
    Duration initialDelay = defaultDelay,
  ]) {
    final status = statusCodeOf(error);
    var baseMs = initialDelay.inMilliseconds;
    if (baseMs > 0 && (status == 429 || _looksRateLimited(error))) {
      baseMs = baseMs < 1500 ? 1500 : baseMs;
    }
    final shift = attempt.clamp(0, 4);
    return Duration(milliseconds: baseMs * (1 << shift));
  }

  static int? statusCodeOf(Object error) {
    final match = RegExp(r'(?:status(?:\s*code)?|http)[^\d]{0,8}(\d{3})')
        .firstMatch(error.toString().toLowerCase());
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  static bool isNotFound(Object error) {
    final status = statusCodeOf(error);
    if (status == 404) return true;
    final text = error.toString().toLowerCase();
    return text.contains('notfound') || text.contains('not found');
  }

  static bool isOutage(Object error) => !isNotFound(error);

  static bool _looksRateLimited(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('429') || text.contains('rate limit');
  }
}
