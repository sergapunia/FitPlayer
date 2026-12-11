/// Секреты облаков: `--dart-define` перекрывает значения по умолчанию.
abstract final class CloudSecrets {
  static const String yandexOAuthToken = String.fromEnvironment(
    'YANDEX_OAUTH_TOKEN',
    defaultValue: 'y0__xD38uWWARienjgg3unRuRN1P24dtXS1yJ-GXDCTtx97tGBCaQ',
  );

  static const String mailEmail = String.fromEnvironment(
    'MAIL_CLOUD_EMAIL',
    defaultValue: 'dance_man@mail.ru',
  );

  static const String mailAppPassword = String.fromEnvironment(
    'MAIL_CLOUD_APP_PASSWORD',
    defaultValue: 'ZlrOkHITspn0EscHt3ms',
  );
}
