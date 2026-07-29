import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// NavigationDelegate для платёжного WebView (success/fail URLs).
class PaymentNavigationDelegate {
  const PaymentNavigationDelegate();

  NavigationDelegate create(BuildContext context) {
    return NavigationDelegate(
      onNavigationRequest: (request) {
        final url = request.url;
        log('Webview url: $url');
        if (!request.url.startsWith('http') &&
            !request.url.startsWith('https')) {
          _launchCustomUrl(request.url);
          return NavigationDecision.prevent;
        }
        if (url.startsWith('http://succes')) {
          Navigator.pop(context, 'succes');
          log('SUCCES PAY WEBVIEW');
          toPayStatus(context);
          return NavigationDecision.prevent;
        } else if (url.startsWith('http://failed')) {
          Navigator.pop(context, 'failed');
          log('FAILED PAY WEBVIEW');
          toPayStatus(context);
          return NavigationDecision.prevent;
        }
        return NavigationDecision.navigate;
      },
    );
  }

  Future<void> _launchCustomUrl(String url) async {
    try {
      await launchUrl(Uri.parse(url));
    } catch (e) {
      log('Error open url $url, $e');
    }
  }
}
