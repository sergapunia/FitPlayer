

class ApiConfig {
  static const String _production = 'http://179.66.187.247:8000';

  static String? _remoteBaseUrl;


  static const bool useDebugPayments = false;



  static const Duration? subscriptionDurationOverride = null;

  static bool get useDebugTinkoffTerminal => useDebugPayments;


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



  static const String appApiKey = String.fromEnvironment(
    'APP_API_KEY',
    defaultValue: 'fp-report-k7m3q1',
  );

  static const String supportReportKey = appApiKey;
}
