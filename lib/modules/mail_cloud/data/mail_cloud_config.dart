class MailCloudConfig {
  const MailCloudConfig._();

  static const String email = 'dance_man@mail.ru';

  static const String appPassword = 'ZlrOkHITspn0EscHt3ms';

  static bool get isConfigured => email.isNotEmpty && appPassword.isNotEmpty;

  static const String webDavHost = 'webdav.cloud.mail.ru';

  static const String webDavBaseUrl = 'https://$webDavHost';

  static const String rootPath = '/';

  static const Duration requestTimeout = Duration(seconds: 15);
}
