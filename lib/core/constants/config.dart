class AppConfig {
  /// Прод FastAPI (должен совпадать с [ApiConfig]).
  static const String backendBaseUrl = 'http://83.222.26.36:8000';

  // Схема возврата из оплаты (должна быть настроена и в приложении, и в ЛК банка)
  static const String paymentReturnUrl = 'fitplayer://payment-return';

  // Схема возврата из Telegram-авторизации (обрабатывается в WebView)
  static const String telegramReturnUrl = 'fitplayer://telegram-return';
}
