import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/webview/riverpod/webview_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WebViewUseCase {
  static Future<void> toWebViewPage(
    BuildContext context,
    Ref ref,
    String url,
  ) async {
    await ref.read(webViewProvider.notifier).initWithUrl(url, context);
    toWebView(context);
  }
}
