import 'package:fitplayer_flutter/core/presentation/widgets/custom_bottom_bar.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/top_bar_with_sign_out.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/audio_player/presentation/pages/audio_player_window.dart';
import 'package:fitplayer_flutter/modules/local_datasource/riverpod/local_data_state.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/pages/dont_active_subscription_body.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/widgets/window_video_palyer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MainTabScreen extends ConsumerStatefulWidget {
  const MainTabScreen({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends ConsumerState<MainTabScreen> {
  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(localDataProvider.notifier).init();
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    globalContext = context;
    PremiumState state = ref.watch(premiumProvider);
    bool isRu = ref.watch(isVisiblePremiumProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            TopBarWithSignOut(),
            body(isRu),
            AudioPlayerWindow(),
            CustomBottomBar(shell: widget.shell),
          ],
        ),
      ),
    );
  }

  Widget body(bool isRu) {
    return ref.read(premiumProvider.notifier).isActive() || !isRu
        ? Expanded(
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [widget.shell, WindowVideoPalyer()],
          ),
        )
        : DontActiveSubscriptionBody();
  }
}
