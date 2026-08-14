import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/webview/riverpod/webview_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

class WebViewPage extends ConsumerStatefulWidget {
  const WebViewPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _WebViewPageState();
}

class _WebViewPageState extends ConsumerState<WebViewPage>
    with WidgetsBindingObserver {
  bool _leftForExternalPay = false;
  bool _didInitialLoad = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_didInitialLoad) return;
      _didInitialLoad = true;
      ref.read(webViewProvider.notifier).loadPage();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _leftForExternalPay = true;
    }
    if (state == AppLifecycleState.resumed && _leftForExternalPay) {
      _leftForExternalPay = false;
      ref.read(paymentTinkofProvider.notifier).resumePendingPaymentIfNeeded();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(webViewProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: state.controller == null
            ? const Center(child: CircularProgressIndicator())
            : WebViewWidget(controller: state.controller!),
      ),
    );
  }
}
