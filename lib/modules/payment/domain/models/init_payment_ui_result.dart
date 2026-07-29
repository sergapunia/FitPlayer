/// Результат init оплаты для presentation-слоя (SnackBar / WebView).
enum InitPaymentUiAction {
  notAuthorized,
  paymentError,
  missingUrl,
  openWebView,
}

class InitPaymentUiResult {
  final InitPaymentUiAction action;
  final String? message;
  final String? paymentUrl;

  const InitPaymentUiResult({
    required this.action,
    this.message,
    this.paymentUrl,
  });

  const InitPaymentUiResult.notAuthorized()
    : action = InitPaymentUiAction.notAuthorized,
      message = 'Пользователь не авторизован',
      paymentUrl = null;

  const InitPaymentUiResult.paymentError(String this.message)
    : action = InitPaymentUiAction.paymentError,
      paymentUrl = null;

  const InitPaymentUiResult.missingUrl()
    : action = InitPaymentUiAction.missingUrl,
      message = 'URL оплаты не найден',
      paymentUrl = null;

  const InitPaymentUiResult.openWebView(String this.paymentUrl)
    : action = InitPaymentUiAction.openWebView,
      message = null;
}
