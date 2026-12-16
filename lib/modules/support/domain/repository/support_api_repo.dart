import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/core/network/app_dio_factory.dart';
import 'package:fitplayer_flutter/modules/support/domain/models/support_report_result.dart';

class SupportApiRepo {
  SupportApiRepo({Dio? dio}) : _dio = dio ?? AppDioFactory.instance.backend;

  final Dio _dio;

  Future<SupportReportResult> sendReport({
    required String comment,
    required String telegram,
    required String userId,
    required String email,
    required String phone,
    required String platform,
    required String appVersion,
    required String subscriptionInfo,
    required String logFilePath,
  }) {
    return SessionLogService.instance.runWithoutAutoReport(() async {
      return _sendReportBody(
        comment: comment,
        telegram: telegram,
        userId: userId,
        email: email,
        phone: phone,
        platform: platform,
        appVersion: appVersion,
        subscriptionInfo: subscriptionInfo,
        logFilePath: logFilePath,
      );
    });
  }

  Future<SupportReportResult> _sendReportBody({
    required String comment,
    required String telegram,
    required String userId,
    required String email,
    required String phone,
    required String platform,
    required String appVersion,
    required String subscriptionInfo,
    required String logFilePath,
  }) async {
    try {
      final logBytes = await SessionLogService.instance.snapshotUtf8Bytes();
      final form = FormData.fromMap({
        'comment': comment,
        'telegram': telegram,
        'user_id': userId,
        'email': email,
        'phone': phone,
        'platform': platform,
        'app_version': appVersion,
        'subscription_info': subscriptionInfo,
        'log_file': MultipartFile.fromBytes(
          logBytes,
          filename: 'session_logs.txt',
        ),
      });

      appLog(
        'Sending support report (${logBytes.length} bytes log, '
        '${SessionLogService.instance.bufferedLineCount} lines)',
        name: 'support',
      );
      final response = await _dio.post<dynamic>(
        '/support/report',
        data: form,
        options: Options(
          headers: {
            'X-FitPlayer-Report-Key': ApiConfig.supportReportKey,
          },
        ),
      );
      final status = response.statusCode ?? 0;
      appLog(
        'Support report HTTP $status: ${response.data}',
        name: 'support',
        level: status >= 200 && status < 300 ? 'info' : 'error',
      );

      if (status < 200 || status > 299) {
        return SupportReportResult(
          success: false,
          message: _messageFromBody(response.data) ?? 'Ошибка отправки отчёта',
        );
      }

      final map = _asMap(response.data);
      return SupportReportResult(
        success: map['success'] == true,
        message: map['message']?.toString() ?? 'Отчёт отправлен',
        sent: (map['sent'] as num?)?.toInt() ?? 0,
      );
    } catch (e, st) {
      appLog(
        'Support report failed: $e',
        name: 'support',
        level: 'error',
        error: e,
        stackTrace: st,
      );
      return SupportReportResult(success: false, message: e.toString());
    }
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

  String? _messageFromBody(dynamic data) {
    try {
      final decoded = data is String ? jsonDecode(data) : data;
      if (decoded is Map && decoded['detail'] is Map) {
        return decoded['detail']['message']?.toString();
      }
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return null;
  }
}
