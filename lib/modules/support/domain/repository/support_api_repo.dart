import 'dart:convert';

import 'package:fitplayer_flutter/core/domain/services/api_config.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/modules/support/domain/models/support_report_result.dart';
import 'package:http/http.dart' as http;

class SupportApiRepo {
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
      // Сначала снимок файла: иначе appLog во время send допишет байты
      // и Content-Length multipart разъедется.
      final logBytes = await SessionLogService.instance.snapshotUtf8Bytes();

      final uri = Uri.parse('${ApiConfig.baseUrl}/support/report');
      final request = http.MultipartRequest('POST', uri);
      request.headers['X-FitPlayer-App-Key'] = ApiConfig.appApiKey;
      request.headers['X-FitPlayer-Report-Key'] = ApiConfig.supportReportKey;
      request.fields.addAll({
        'comment': comment,
        'telegram': telegram,
        'user_id': userId,
        'email': email,
        'phone': phone,
        'platform': platform,
        'app_version': appVersion,
        'subscription_info': subscriptionInfo,
      });
      request.files.add(
        http.MultipartFile.fromBytes(
          'log_file',
          logBytes,
          filename: 'session_logs.txt',
        ),
      );

      appLog(
        'Sending support report to $uri (${logBytes.length} bytes log, '
        '${SessionLogService.instance.bufferedLineCount} lines)',
        name: 'support',
      );
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      appLog(
        'Support report HTTP ${response.statusCode}: ${response.body}',
        name: 'support',
        level: response.statusCode >= 200 && response.statusCode < 300
            ? 'info'
            : 'error',
      );

      if (response.statusCode < 200 || response.statusCode > 299) {
        String message = 'Ошибка отправки отчёта';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['detail'] is Map) {
            message = decoded['detail']['message']?.toString() ?? message;
          } else if (decoded is Map && decoded['message'] != null) {
            message = decoded['message'].toString();
          }
        } catch (_) {}
        return SupportReportResult(success: false, message: message);
      }

      final map = jsonDecode(response.body) as Map<String, dynamic>;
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
}
