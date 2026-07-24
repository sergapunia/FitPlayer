import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/dialog_info_payment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

final webViewProvider = StateNotifierProvider<WebViewNotifier, WebViewState>(
  (ref) => WebViewNotifier(ref: ref),
);

class WebViewNotifier extends StateNotifier<WebViewState> {
  Ref ref;
  WebViewNotifier({required this.ref}) : super(WebViewState());
  Future<void> initWithUrl(String url, BuildContext context) async {
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    controller.setNavigationDelegate(paymentDelegate(context));
    state = state.copyWith(currentUrl: url, controller: controller);
  }

  NavigationDelegate paymentDelegate(BuildContext context) {
    return NavigationDelegate(
      onNavigationRequest: (request) {
        String url = request.url;
        log("Webview url: $url");
        if (!request.url.startsWith('http') &&
            !request.url.startsWith('https')) {
          _launchCustomUrl(request.url);
          return NavigationDecision.prevent;
        }
        if (url.startsWith('http://succes')) {
          Navigator.pop(context, "succes");
          log("SUCCES PAY WEBVIEW");
          // ref.read(paymentTinkofProvider.notifier).chekCurrentPayment();
          toPayStatus(context);
          return NavigationDecision.prevent;
        } else if (url.startsWith('http://failed')) {
          Navigator.pop(context, 'failed');
          log("FAILED PAY WEBVIEW");
          // ref.read(paymentTinkofProvider.notifier).chekCurrentPayment();
          toPayStatus(context);
          return NavigationDecision.prevent;
        }
        return NavigationDecision.navigate;
      },
      // onPageFinished: (url) {
      //   log("Page finished loading: $url");
      //   if (url.contains('success')) {
      //     Navigator.pop(context,);
      //   } else if (url.contains('fail')) {
      //     Navigator.pop(context, 'fail');
      //   }
      // },
    );
  }

  void _launchCustomUrl(String url) async {
    try {
      await launchUrl(Uri.parse(url));
    } catch (e) {
      log("Error open url $url, $e");
    }
  }

  void _handlePaymentResult(bool success, BuildContext context) {
    // Future.microtask(() async {
    //   if (!context.mounted) return;
    //   RouteMain.toMain(context);
    //   if (context.mounted) {
    //     PremiumUseCase.showResultStatusPay(success, context);
    //   }
    //   ref.read(userProvider.notifier).initUser();
    // });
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
