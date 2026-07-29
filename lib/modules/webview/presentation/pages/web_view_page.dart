import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/webview/riverpod/webview_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

class WebViewPage extends ConsumerStatefulWidget {
  const WebViewPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _WebViewPageState();
}

class _WebViewPageState extends ConsumerState<WebViewPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(webViewProvider.notifier).loadPage();
    });
  }

  @override
  Widget build(BuildContext context) {
    WebViewState state = ref.watch(webViewProvider);
    ref.listen(webViewProvider, (old, newData) {
      if (old?.controller != newData.controller ||
          old?.currentUrl != newData.currentUrl) {
        ref.read(webViewProvider.notifier).loadPage();
      }
    });
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child:
            state.controller == null
                ? const Center(child: CircularProgressIndicator())
                : WebViewWidget(controller: state.controller!),
      ),
    );
  }
}
