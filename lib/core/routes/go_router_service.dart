import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/core/presentation/pages/home_screen.dart';
import 'package:fitplayer_flutter/core/presentation/pages/main_tab_screen.dart';
import 'package:fitplayer_flutter/core/riverpod/nav_path_state.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/pages/premium_pay_screen.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/payment_tinkof_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/pages/only_playlistScreen.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/pages/playlists_screen.dart';
import 'package:fitplayer_flutter/modules/auth/presentation/pages/sign_in_screen.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/pages/downloads_screen.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/pages/profile_screen.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/pages/video_player_screen.dart';
import 'package:fitplayer_flutter/modules/webview/presentation/pages/web_view_page.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/widgets/dialog_info_payment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

bool _isEmailVerifiedEnough() {
  if (!isConnectInterner) return true;
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  return user.emailVerified;
}

final GoRouter router = GoRouter(
  initialLocation: "/yandexMain",
  redirect: (context, state) async {
    log("NAVIGATOR PATH: ${state.matchedLocation}");
    final container = ProviderScope.containerOf(context);
    final isUser = container.read(uidUserFirebase);
    final isAuthScreen = state.matchedLocation == "/auth";
    final verified = _isEmailVerifiedEnough();
    await Future.microtask(() {
      container
          .read(navPathState.notifier)
          .update((o) => state.matchedLocation);
    });
    if (!isAuthScreen && (isUser == null || !verified)) {
      return "/auth";
    } else if (isAuthScreen && isUser != null && verified) {
      return "/yandexMain";
    }
    if (state.matchedLocation == "/payStatus") {
      log("REDIRECT GO router for payment");
      container.read(paymentTinkofProvider.notifier).chekCurrentPayment();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        DialogService.showMyDialog(
          globalContext,
          (dContext) => DialogInfoPayment(),
        );
      });
      return "/yandexMain";
    }

    return null;
  },
  routes: [
    GoRoute(path: "/auth", builder: (context, state) => SignInScreen()),
    GoRoute(
      path: "/videoPlayer",
      builder: (context, state) => VideoPlayerScreen(),
    ),
    GoRoute(path: "/webView", builder: (context, state) => WebViewPage()),
    GoRoute(
      path: "/premiumPay",
      builder: (context, state) => PremiumPayScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainTabScreen(shell: navigationShell);
      },
      branches: [yandexBranch,if(SharedService.pref.getBool("isDow")==true) localBranch, playlistBranch, profileBranch],
    ),
  ],
);

StatefulShellBranch profileBranch = StatefulShellBranch(
  routes: [
    GoRoute(path: "/profile", builder: (context, state) => ProfileScreen()),
  ],
);

StatefulShellBranch playlistBranch = StatefulShellBranch(
  routes: [
    GoRoute(
      path: "/playlistMain",
      builder: (context, state) => PlaylistsScreen(),
    ),
    GoRoute(
      path: "/onlyPlaylist",
      builder: (context, state) => OnlyPlaylistscreen(),
    ),

    // payStatus
  ],
);
StatefulShellBranch localBranch = StatefulShellBranch(
  routes: [
    GoRoute(path: "/localMain", builder: (context, state) => LocalFilesView()),
  ],
);
StatefulShellBranch yandexBranch = StatefulShellBranch(
  routes: [
    GoRoute(path: "/yandexMain", builder: (context, state) => HomeScreen()),
  ],
);

void toProfile(BuildContext context) {
  _toGo(context, "/profile");
}

void toOnlyPlaylistScreen(BuildContext context) {
  _toPush(context, "/onlyPlaylist");
}

void toVideoPlayer(BuildContext context) {
  _toPush(context, "/videoPlayer");
}

void toYandexMain(BuildContext context) {
  _toGo(context, "/yandexMain");
}

void toAuth(BuildContext context) {
  _toGo(context, "/auth");
}

Future<void> toWebView(BuildContext context) async {
  await context.push<String>('/webView');
}

void toPremiumPay(BuildContext context) {
  _toPush(context, "/premiumPay");
}

void goPremiumPay(BuildContext context) {
  _toGo(context, "/premiumPay");
}

void toPayStatus(BuildContext context) {
  _toGo(context, "/payStatus");
}

void _toPush(BuildContext context, String path) {
  if (context.mounted) {
    context.push(path);
  }
}

void _toGo(BuildContext context, String path) {
  if (context.mounted) {
    context.go(path);
  }
}
