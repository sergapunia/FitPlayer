import 'package:fitplayer_flutter/modules/mail_cloud/domain/models/mail_cloud_enums.dart';

class MailCloudException implements Exception {
  final MailCloudErrorType type;
  final int? statusCode;
  final String? message;

  const MailCloudException(
    this.type, {
    this.statusCode,
    this.message,
  });

  factory MailCloudException.fromStatusCode(int statusCode, [String? message]) {
    final type = switch (statusCode) {
      401 || 403 => MailCloudErrorType.unauthorized,
      404 => MailCloudErrorType.notFound,
      429 => MailCloudErrorType.rateLimited,
      _ => MailCloudErrorType.invalidResponse,
    };
    return MailCloudException(
      type,
      statusCode: statusCode,
      message: message,
    );
  }

  factory MailCloudException.network(Object error) {
    return MailCloudException(
      MailCloudErrorType.networkError,
      message: '$error',
    );
  }

  @override
  String toString() {
    final codePart = statusCode != null ? ' (HTTP $statusCode)' : '';
    final msgPart =
        message != null && message!.isNotEmpty ? ': $message' : '';
    return 'MailCloudException[$type]$codePart$msgPart';
  }
}
