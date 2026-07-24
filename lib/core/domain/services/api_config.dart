/// Конфиг API и тестового режима оплаты.
///
/// Прод (дефолт):
///   [useDebugPayments] = false → prod-терминал, длительность из тарифа (месяц).
///
/// Быстрый дебаг без правок бэка:
///   [useDebugPayments] = true  → test-терминал + подписка на 1 минуту.
///
/// Переопределение URL: `--dart-define=API_BASE_URL=http://127.0.0.1:8000`
class ApiConfig {
  static const String _production = 'http://83.222.26.36:8000';

  /// Единый переключатель тестовых платежей.
  /// `false` — прод (месяц). `true` — debug-терминал + 1 минута.
  static const bool useDebugPayments = false;

  /// Явная длительность с фронта. `null` = авто:
  ///   debug → 1 минута, прод → из тарифа Firebase.
  /// Можно задать вручную, например `Duration(minutes: 2)`.
  static const Duration? subscriptionDurationOverride = null;

  static bool get useDebugTinkoffTerminal => useDebugPayments;

  /// Что уйдёт в `durationMs` на init. `null` — бэкенд берёт месяц из тарифа.
  static Duration? get effectiveSubscriptionDuration {
    if (subscriptionDurationOverride != null) {
      return subscriptionDurationOverride;
    }
    if (useDebugPayments) {
      return const Duration(minutes: 1);
    }
    return null;
  }

  static String get baseUrl {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _production;
  }
}
