/// Конфиг API и тестового режима оплаты.
///
/// Прод (дефолт):
///   [useDebugPayments] = false → prod-терминал, длительность из тарифа.
///
/// Debug:
///   [useDebugPayments] = true  → test-терминал, длительность из тарифа
///   (месяц / 3 месяца / год — как в Firebase).
///
/// Короткая подписка для быстрых тестов renew:
///   задай [subscriptionDurationOverride], например `Duration(minutes: 1)`.
///
/// Переопределение URL: `--dart-define=API_BASE_URL=http://127.0.0.1:8000`
class ApiConfig {
  static const String _production = 'http://179.66.187.247:8000';

  static String? _remoteBaseUrl;

  /// Тестовый терминал Tinkoff. На длительность тарифа не влияет.
  static const bool useDebugPayments = false;

  /// Явная длительность с фронта. `null` = из тарифа Firebase.
  /// Пример для renew-теста: `Duration(minutes: 1)`.
  static const Duration? subscriptionDurationOverride = null;

  static bool get useDebugTinkoffTerminal => useDebugPayments;

  /// Что уйдёт в `durationMs` на init. `null` — бэкенд берёт срок из тарифа.
  static Duration? get effectiveSubscriptionDuration {
    final override = subscriptionDurationOverride;
    if (override != null && override.inMilliseconds > 0) {
      return override;
    }
    return null;
  }

  static void applyRemoteBaseUrl(String? url) {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _remoteBaseUrl = null;
      return;
    }
    _remoteBaseUrl = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static String get baseUrl {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    final remote = _remoteBaseUrl;
    if (remote != null && remote.isNotEmpty) return remote;
    return _production;
  }

  /// Общий ключ приложения: X-FitPlayer-App-Key.
  /// На сервере тот же в APP_API_KEY / SUPPORT_REPORT_KEY.
  static const String appApiKey = String.fromEnvironment(
    'APP_API_KEY',
    defaultValue: 'fp-report-k7m3q1',
  );

  static const String supportReportKey = appApiKey;
}
