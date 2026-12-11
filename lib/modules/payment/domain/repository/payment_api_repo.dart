import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_api_results.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';
import 'package:http/http.dart' as http;

/// Клиент FastAPI payments. Вся логика Tinkoff/Firebase на сервере.
class PaymentApiRepo {
  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query);
  }

  Map<String, dynamic> _debugField() => {
        'isDebug': ApiConfig.useDebugTinkoffTerminal,
      };

  Map<String, dynamic> _initExtras() {
    final extras = <String, dynamic>{..._debugField()};
    final override = ApiConfig.effectiveSubscriptionDuration;
    if (override != null && override.inMilliseconds > 0) {
      extras['durationMs'] = override.inMilliseconds;
    }
    return extras;
  }

  Map<String, String> _debugQuery() => {
        'isDebug': ApiConfig.useDebugTinkoffTerminal.toString(),
      };

  Future<Map<String, String>> _headers({bool json = false}) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      'Accept': 'application/json',
      'X-FitPlayer-App-Key': ApiConfig.appApiKey,
      if (json) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static const _retryableClientErrors = [
    'Bad file descriptor',
    'Connection reset',
    'Connection closed',
    'Connection refused',
    'Software caused connection abort',
    'Operation timed out',
    'TimeoutException',
    'Failed host lookup',
  ];

  bool _isRetryableClientError(Object e) {
    final text = e.toString();
    if (e is SocketException || e is TimeoutException) return true;
    return _retryableClientErrors.any(text.contains);
  }

  Future<T?> _withRetry<T>(
    Future<T?> Function() action, {
    int attempts = 3,
    Duration delay = const Duration(milliseconds: 400),
  }) async {
    Object? lastError;
    for (var i = 0; i < attempts; i++) {
      try {
        return await action();
      } catch (e) {
        lastError = e;
        final canRetry = i < attempts - 1 && _isRetryableClientError(e);
        if (!canRetry) rethrow;
        await Future<void>.delayed(delay * (i + 1));
      }
    }
    throw lastError ?? StateError('retry failed');
  }

  void _logServerTrace(String operation, Map<String, dynamic> map) {
    final logs = _parseLogs(map['logs']);
    final details = _parseDetails(map['details']);
    final errorCode = map['errorCode']?.toString() ?? '';
    // Гонка сразу после регистрации — не эскалируем в auto-report.
    final softUserMissing = errorCode == 'USER_NOT_FOUND';
    appLog(
      '[$operation] server details: ${jsonEncode(details)}',
      name: 'payments.server',
    );
    for (final entry in logs) {
      var level = entry.level == 'error'
          ? 'error'
          : entry.level == 'warning'
          ? 'warning'
          : 'info';
      if (softUserMissing && level == 'error') level = 'warning';
      appLog(
        entry.toString(),
        name: 'payments.server.$operation',
        level: level,
      );
    }
    if (errorCode.isNotEmpty && errorCode != '0') {
      appLog(
        '[$operation] errorCode=$errorCode message=${map['message']}',
        name: 'payments.server',
        level: softUserMissing ? 'warning' : 'error',
      );
    } else if (map['message'] != null &&
        map['message'].toString().isNotEmpty) {
      appLog(
        '[$operation] message=${map['message']}',
        name: 'payments.server',
      );
    }
  }

  void _logHttpError(String operation, http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is Map<String, dynamic>) {
          _logServerTrace('$operation.http_error', detail);
          return;
        }
        _logServerTrace('$operation.http_error', decoded);
        return;
      }
    } catch (_) {}
    appLog(
      '[$operation] HTTP ${response.statusCode}: ${response.body}',
      name: 'payments.server',
      level: 'error',
    );
  }

  List<ServerTraceLog> _parseLogs(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => ServerTraceLog.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Map<String, dynamic> _parseDetails(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return {};
  }

  SubscriptionUserModel? _parseSubscription(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return SubscriptionUserModel.fromMap(raw);
    }
    if (raw is Map) {
      return SubscriptionUserModel.fromMap(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<List<PremiumItem>> fetchPremiumItems() async {
    try {
      return await _withRetry(() async {
        final response = await http.get(
          _uri('/payments/plans'),
          headers: await _headers(),
        );
        appLog(
          'fetchPremiumItems HTTP ${response.statusCode}',
          name: 'payments.client',
        );
        if (response.statusCode < 200 || response.statusCode > 299) {
          _logHttpError('fetchPremiumItems', response);
          return const <PremiumItem>[];
        }
        final decoded = jsonDecode(response.body);
        return PremiumItem.parsePlansResponse(decoded);
      }) ??
          const <PremiumItem>[];
    } catch (e, st) {
      appLog(
        'fetchPremiumItems error: $e',
        name: 'payments.client',
        level: 'error',
        error: e,
        stackTrace: st,
      );
      return const <PremiumItem>[];
    }
  }

  Future<InitPaymentResult> initPayment({
    required String userId,
    required String subscriptionId,
    String? email,
    String? phone,
  }) async {
    try {
      final response = await http.post(
        _uri('/payments/init'),
        headers: await _headers(json: true),
        body: jsonEncode({
          'userId': userId,
          'subscriptionId': subscriptionId,
          if (email != null) 'email': email,
          if (phone != null) 'phone': phone,
          ..._initExtras(),
        }),
      );
      appLog('initPayment HTTP ${response.statusCode}', name: 'payments.client');
      if (response.statusCode < 200 || response.statusCode > 299) {
        _logHttpError('initPayment', response);
        return const InitPaymentResult(payData: null);
      }
      final map = jsonDecode(response.body) as Map<String, dynamic>;
      _logServerTrace('initPayment', map);
      return InitPaymentResult(
        payData: PaymentDataModel(
          success: map['success'] == true,
          errorCode: map['errorCode']?.toString() ?? '',
          terminalKey: '',
          status: map['status']?.toString() ?? '',
          paymentId: map['paymentId']?.toString() ?? '',
          orderId: map['orderId']?.toString() ?? '',
          amount: (map['amount'] as num?)?.toInt() ?? 0,
          paymentURL: map['paymentURL']?.toString() ?? '',
        ),
        logs: _parseLogs(map['logs']),
        details: _parseDetails(map['details']),
      );
    } catch (e, st) {
      appLog('initPayment error: $e', name: 'payments.client', level: 'error', error: e, stackTrace: st);
      return const InitPaymentResult(payData: null);
    }
  }

  Future<ConfirmPaymentResult?> confirmPayment({
    required String userId,
    required String paymentId,
  }) async {
    try {
      final response = await http.post(
        _uri('/payments/confirm'),
        headers: await _headers(json: true),
        body: jsonEncode({
          'userId': userId,
          'paymentId': paymentId,
          ..._debugField(),
        }),
      );
      appLog('confirmPayment HTTP ${response.statusCode}', name: 'payments.client');
      if (response.statusCode < 200 || response.statusCode > 299) {
        _logHttpError('confirmPayment', response);
        return null;
      }
      final map = jsonDecode(response.body) as Map<String, dynamic>;
      _logServerTrace('confirmPayment', map);
      final status = StatusPayModel(
        succes: map['success'] == true,
        errorCode: map['errorCode']?.toString() ?? '',
        message: map['message']?.toString() ?? '',
        terminalKey: '',
        status: map['status']?.toString() ?? '',
        paymentId: map['paymentId']?.toString() ?? paymentId,
        orderId: map['orderId']?.toString() ?? '',
        params: const [],
        amount: (map['amount'] as num?)?.toInt() ?? 0,
      );
      return ConfirmPaymentResult(
        status: status,
        subscriptionApplied: map['subscriptionApplied'] == true,
        subscription: _parseSubscription(map['subscription']),
        logs: _parseLogs(map['logs']),
        details: _parseDetails(map['details']),
      );
    } catch (e, st) {
      appLog('confirmPayment error: $e', name: 'payments.client', level: 'error', error: e, stackTrace: st);
      return null;
    }
  }

  Future<CancelSubscriptionResult> cancelSubscription({
    required String userId,
  }) async {
    try {
      final response = await http.post(
        _uri('/payments/cancel'),
        headers: await _headers(json: true),
        body: jsonEncode({
          'userId': userId,
          ..._debugField(),
        }),
      );
      appLog('cancelSubscription HTTP ${response.statusCode}', name: 'payments.client');
      if (response.statusCode < 200 || response.statusCode > 299) {
        _logHttpError('cancelSubscription', response);
        return const CancelSubscriptionResult(
          success: false,
          refundAmount: 0,
          message: 'Ошибка запроса отмены',
          errorCode: 'HTTP_ERROR',
        );
      }
      final map = jsonDecode(response.body) as Map<String, dynamic>;
      _logServerTrace('cancelSubscription', map);
      return CancelSubscriptionResult(
        success: map['success'] == true,
        refundAmount: (map['refundAmount'] as num?)?.toInt() ?? 0,
        message: map['message']?.toString() ?? '',
        errorCode: map['errorCode']?.toString() ?? '',
        logs: _parseLogs(map['logs']),
        details: _parseDetails(map['details']),
      );
    } catch (e, st) {
      appLog('cancelSubscription error: $e', name: 'payments.client', level: 'error', error: e, stackTrace: st);
      return CancelSubscriptionResult(
        success: false,
        refundAmount: 0,
        message: e.toString(),
        errorCode: 'CLIENT_EXCEPTION',
      );
    }
  }

  Future<SubscriptionSyncResult?> syncSubscription({
    required String userId,
  }) async {
    try {
      return await _withRetry(() async {
        final response = await http.get(
          _uri('/payments/subscription/$userId', _debugQuery()),
          headers: await _headers(),
        );
        appLog('syncSubscription HTTP ${response.statusCode}', name: 'payments.client');
        if (response.statusCode < 200 || response.statusCode > 299) {
          _logHttpError('syncSubscription', response);
          return null;
        }
        final map = jsonDecode(response.body) as Map<String, dynamic>;
        _logServerTrace('syncSubscription', map);
        return SubscriptionSyncResult(
          active: map['active'] == true,
          expiredAndCleared: map['expiredAndCleared'] == true,
          renewed: map['renewed'] == true,
          autoRenew: map['autoRenew'] == true,
          remainingMs: (map['remainingMs'] as num?)?.toInt() ?? 0,
          refundAmount: (map['refundAmount'] as num?)?.toInt() ?? 0,
          subscription: _parseSubscription(map['subscription']),
          message: map['message']?.toString() ?? '',
          errorCode: map['errorCode']?.toString() ?? '',
          logs: _parseLogs(map['logs']),
          details: _parseDetails(map['details']),
        );
      });
    } catch (e, st) {
      appLog('syncSubscription error: $e', name: 'payments.client', level: 'error', error: e, stackTrace: st);
      return null;
    }
  }
}
