import 'package:fitplayer_flutter/core/domain/services/api_config.dart';

class AppConfig {
  /// Прод FastAPI. В рантайме берётся из Remote Config / [ApiConfig].
  static String get backendBaseUrl => ApiConfig.baseUrl;

  static const String paymentReturnUrl = 'fitplayer://payment-return';

  static const String telegramReturnUrl = 'fitplayer://telegram-return';
}
