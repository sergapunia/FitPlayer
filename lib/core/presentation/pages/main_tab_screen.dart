import 'package:fitplayer_flutter/core/constants/debug_flags.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/custom_bottom_bar.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/top_bar_with_sign_out.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/audio_player/presentation/pages/audio_player_window.dart';
import 'package:fitplayer_flutter/modules/audio_player/presentation/pages/now_playing_overlay.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/local_datasource/riverpod/local_data_state.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/download_window_widget.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:fitplayer_flutter/modules/payment/domain/services/subscription_status_service.dart';
import 'package:fitplayer_flutter/modules/payment/presentation/pages/dont_active_subscription_body.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/video_player/presentation/widgets/window_video_palyer.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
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

  bool _canYandexFolderBack(YandexDiscState yandex) {
    return yandex.pathStack.isNotEmpty ||
        yandex.currentPath != 'disk:/$baseFolderYandex/';
  }

  bool _canLocalFolderBack(LocalFilesState local) {
    return local.pathStack.isNotEmpty || local.currentPath.isNotEmpty;
  }

  bool _shouldHandleInternally(BuildContext context) {
    final player = ref.read(audioPlayerProvider);
    if (player.isExpanded) return true;
    if (context.canPop()) return true;
    final location = GoRouterState.of(context).matchedLocation;
    if (location == '/yandexMain' &&
        _canYandexFolderBack(ref.read(yandexDiscState))) {
      return true;
    }
    if (location == '/localMain' &&
        _canLocalFolderBack(ref.read(localFilesProvider))) {
      return true;
    }
    return false;
  }

  /// Системная «Назад»: плеер → маршрут → папка; иначе свернуть приложение.
  void _onSystemBack() {
    final player = ref.read(audioPlayerProvider);
    if (player.isExpanded) {
      ref.read(audioPlayerProvider.notifier).collapse();
      return;
    }
    if (context.canPop()) {
      context.pop();
      return;
    }
    final location = GoRouterState.of(context).matchedLocation;
    if (location == '/yandexMain' &&
        _canYandexFolderBack(ref.read(yandexDiscState))) {
      ref.read(yandexDiscState.notifier).goBack();
      return;
    }
    if (location == '/localMain' &&
        _canLocalFolderBack(ref.read(localFilesProvider))) {
      ref.read(localFilesProvider.notifier).goBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    globalContext = context;
    final premium = ref.watch(premiumProvider);
    // Полный режим (не «сырой» isRu): учитывает is_examination.
    final isFullAccess = ref.watch(isVisiblePremiumProvider);
    final player = ref.watch(audioPlayerProvider);
    // Следим за стеками папок, чтобы canPop обновлялся.
    ref.watch(yandexDiscState);
    ref.watch(localFilesProvider);
    GoRouterState.of(context).matchedLocation;

    final isActive = DebugFlags.unlockPremium ||
        const SubscriptionStatusService().isContentUnlocked(
          premiumDuration: premium.premiumDuration,
          demoDuration: premium.demoDuration,
          isAdmin: premium.isAdmin,
        );
    final playerVisible =
        (player.isTrackView || player.isLoad) && !player.isExpanded;

    final handleInternally = _shouldHandleInternally(context);

    return PopScope(
      canPop: !handleInternally,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _onSystemBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  const TopBarWithSignOut(),
                  const DownloadWindowWidget(),
                  body(
                    isFullAccess: isFullAccess,
                    isActive: isActive,
                    isLoading: premium.isLoading,
                  ),
                  const AudioPlayerWindow(),
                  CustomBottomBar(
                    shell: widget.shell,
                    flattenTop: playerVisible,
                  ),
                ],
              ),
            ),
            const Positioned.fill(child: NowPlayingOverlay()),
          ],
        ),
      ),
    );
  }

  Widget body({
    required bool isFullAccess,
    required bool isActive,
    required bool isLoading,
  }) {
    // Лоадер только при самом первом определении подписки,
    // чтобы resume/синк не размонтировали уже открытый контент.
    if (isFullAccess && isLoading && !isActive) {
      return const Expanded(
        child: Center(child: CircularProgressIndicator()),
      );
    }
    // Review (не РФ + проверка вкл): контент без подписки.
    // Полный режим: нужен активный premium/demo.
    return isActive || !isFullAccess
        ? Expanded(
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [widget.shell, const WindowVideoPalyer()],
          ),
        )
        : const DontActiveSubscriptionBody();
  }
}
