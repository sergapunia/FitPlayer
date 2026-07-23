class AppConfig {
  // Замените на реальный адрес вашего бэкенда
  // Для Android-эмулятора: http://10.0.2.2:PORT
  // Для iOS-симулятора: http://localhost:PORT
  static const String backendBaseUrl = 'https://your-backend.example.com';

  // Схема возврата из оплаты (должна быть настроена и в приложении, и в ЛК банка)
  static const String paymentReturnUrl = 'fitplayer://payment-return';

  // Схема возврата из Telegram-авторизации (обрабатывается в WebView)
  static const String telegramReturnUrl = 'fitplayer://telegram-return';
}
