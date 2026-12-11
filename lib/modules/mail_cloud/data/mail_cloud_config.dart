import 'package:fitplayer_flutter/core/constants/cloud_secrets.dart';

class MailCloudConfig {
  const MailCloudConfig._();

  static const String email = CloudSecrets.mailEmail;

  static const String appPassword = CloudSecrets.mailAppPassword;

  static bool get isConfigured => email.isNotEmpty && appPassword.isNotEmpty;

  static const String webDavHost = 'webdav.cloud.mail.ru';

  static const String webDavBaseUrl = 'https://$webDavHost';

  static const String rootPath = '/';

  static const Duration requestTimeout = Duration(seconds: 15);
}
