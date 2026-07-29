import 'package:fitplayer_flutter/modules/webview/domain/services/payment_navigation_delegate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:webview_flutter/webview_flutter.dart';

final webViewProvider = StateNotifierProvider<WebViewNotifier, WebViewState>(
  (ref) => WebViewNotifier(ref: ref),
);

class WebViewNotifier extends StateNotifier<WebViewState> {
  Ref ref;
  final PaymentNavigationDelegate _paymentNav = const PaymentNavigationDelegate();

  WebViewNotifier({required this.ref}) : super(WebViewState());

  Future<void> initWithUrl(String url, BuildContext context) async {
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    controller.setNavigationDelegate(_paymentNav.create(context));
    state = state.copyWith(currentUrl: url, controller: controller);
  }

  Future<void> loadPage() async {
    if (state.currentUrl != null) {
      await state.controller?.loadRequest(Uri.parse(state.currentUrl ?? ""));
    }
  }
}

class WebViewState {
  final String? currentUrl;
  final WebViewController? controller;
  WebViewState({this.currentUrl, this.controller});

  WebViewState copyWith({String? currentUrl, WebViewController? controller}) {
    return WebViewState(
      currentUrl: currentUrl ?? this.currentUrl,
      controller: controller ?? this.controller,
    );
  }
}
