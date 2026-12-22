import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/core/network/app_dio_factory.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_api_results.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/payment_data_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/premium_item.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/status_pay_model.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/subscription_user_model.dart';

class PaymentApiRepo {
  PaymentApiRepo({Dio? dio}) : _dio = dio ?? AppDioFactory.instance.backend;

  final Dio _dio;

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

  Map<String, String> _headers({bool json = false}) {
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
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
    if (e is SocketException || e is TimeoutException || e is DioException) {
      return true;
    }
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

  int _status(Response<dynamic> response) => response.statusCode ?? 0;

  dynamic _data(Response<dynamic> response) => response.data;

  String _bodyText(dynamic data) {
    if (data == null) return '';
    if (data is String) return data;
    try {
      return jsonEncode(data);
    } catch (_) {
      return data.toString();
    }
  }

  void _logServerTrace(String operation, Map<String, dynamic> map) {
    final logs = _parseLogs(map['logs']);
    final details = _parseDetails(map['details']);
    final errorCode = map['errorCode']?.toString() ?? '';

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

  void _logHttpError(String operation, int status, dynamic data) {
    try {
      final decoded = data is String ? jsonDecode(data) : data;
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is Map<String, dynamic>) {
          _logServerTrace('$operation.http_error', detail);
          return;
        }
        _logServerTrace('$operation.http_error', decoded);
        return;
      }
      if (decoded is Map) {
        _logServerTrace(
          '$operation.http_error',
          Map<String, dynamic>.from(decoded),
        );
        return;
      }
    } catch (_) {}
    appLog(
      '[$operation] HTTP $status: ${_bodyText(data)}',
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

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return <String, dynamic>{};
  }

  Future<List<PremiumItem>> fetchPremiumItems() async {
    try {
      return await _withRetry(() async {
        final response = await _dio.get<dynamic>(
          '/payments/plans',
          options: Options(headers: _headers()),
        );
        appLog(
          'fetchPremiumItems HTTP ${_status(response)}',
          name: 'payments.client',
        );
        if (_status(response) < 200 || _status(response) > 299) {
          _logHttpError('fetchPremiumItems', _status(response), _data(response));
          return const <PremiumItem>[];
        }
        return PremiumItem.parsePlansResponse(_data(response));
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
      final response = await _dio.post<dynamic>(
        '/payments/init',
        data: {
          'userId': userId,
          'subscriptionId': subscriptionId,
          if (email != null) 'email': email,
          if (phone != null) 'phone': phone,
          ..._initExtras(),
        },
        options: Options(headers: _headers(json: true)),
      );
      appLog('initPayment HTTP ${_status(response)}', name: 'payments.client');
      if (_status(response) < 200 || _status(response) > 299) {
        _logHttpError('initPayment', _status(response), _data(response));
        return const InitPaymentResult(payData: null);
      }
      final map = _asMap(_data(response));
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
      final response = await _dio.post<dynamic>(
        '/payments/confirm',
        data: {
          'userId': userId,
          'paymentId': paymentId,
          ..._debugField(),
        },
        options: Options(headers: _headers(json: true)),
      );
      appLog('confirmPayment HTTP ${_status(response)}', name: 'payments.client');
      if (_status(response) < 200 || _status(response) > 299) {
        _logHttpError('confirmPayment', _status(response), _data(response));
        return null;
      }
      final map = _asMap(_data(response));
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
      final response = await _dio.post<dynamic>(
        '/payments/cancel',
        data: {
          'userId': userId,
          ..._debugField(),
        },
        options: Options(headers: _headers(json: true)),
      );
      appLog('cancelSubscription HTTP ${_status(response)}', name: 'payments.client');
      if (_status(response) < 200 || _status(response) > 299) {
        _logHttpError('cancelSubscription', _status(response), _data(response));
        return const CancelSubscriptionResult(
          success: false,
          refundAmount: 0,
          message: 'Ошибка запроса отмены',
          errorCode: 'HTTP_ERROR',
        );
      }
      final map = _asMap(_data(response));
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
    List<String> pendingPaymentIds = const [],
  }) async {
    try {
      return await _withRetry(() async {
        final ids = pendingPaymentIds
            .map((id) => id.trim())
            .where((id) => id.isNotEmpty)
            .toList();
        final response = await _dio.get<dynamic>(
          '/payments/subscription/$userId',
          queryParameters: {
            ..._debugQuery(),
            if (ids.isNotEmpty) 'pendingPaymentIds': ids.join(','),
          },
          options: Options(headers: _headers()),
        );
        appLog('syncSubscription HTTP ${_status(response)}', name: 'payments.client');
        if (_status(response) < 200 || _status(response) > 299) {
          _logHttpError('syncSubscription', _status(response), _data(response));
          return null;
        }
        final map = _asMap(_data(response));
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
