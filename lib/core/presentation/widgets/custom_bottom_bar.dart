import 'package:fitplayer_flutter/core/domain/services/home_tab_tap_policy.dart';
import 'package:fitplayer_flutter/core/riverpod/is_active_downloading.dart';
import 'package:fitplayer_flutter/core/routes/main_tab_index.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomBottomBar extends ConsumerStatefulWidget {
  const CustomBottomBar({
    super.key,
    required this.shell,
    this.flattenTop = false,
  });
  final StatefulNavigationShell shell;
  /// Когда поверх виден mini-player — без верхних скруглений.
  final bool flattenTop;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _CustomBottomBarState();
}

class _CustomBottomBarState extends ConsumerState<CustomBottomBar> {
  void onTap(int visualIndex, bool showDownloads) {
    final shellIndex = MainTabIndex.toShell(
      visualIndex: visualIndex,
      showDownloads: showDownloads,
    );
    if (shellIndex == MainTabIndex.yandex) {
      _onHomeTap();
      return;
    }
    widget.shell.goBranch(shellIndex);
  }

  void _onHomeTap() {
    final yandex = ref.read(yandexDiscState);
    final insideFolder = yandex.pathStack.isNotEmpty ||
        yandex.currentPath != 'disk:/$baseFolderYandex/';
    final action = const HomeTabTapPolicy().resolve(
      alreadyOnHome: widget.shell.currentIndex == MainTabIndex.yandex,
      insideFolder: insideFolder,
    );
    switch (action) {
      case HomeTabTapAction.switchToHome:
        widget.shell.goBranch(MainTabIndex.yandex);
      case HomeTabTapAction.goToRoot:
        ref.read(yandexDiscState.notifier).goToRoot();
      case HomeTabTapAction.none:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showDownloads = ref.watch(isDownloadingProvider);
    final itemsList = [
      {"name": "Дом", "icon": Icons.home_outlined, "active": Icons.home_rounded},
      if (showDownloads)
        {
          "name": "Загрузки",
          "icon": Icons.download_outlined,
          "active": Icons.download_rounded,
        },
      {
        "name": "Плейлист",
        "icon": Icons.library_music_outlined,
        "active": Icons.library_music_rounded,
      },
      {
        "name": "Профиль",
        "icon": Icons.person_outline_rounded,
        "active": Icons.person_rounded,
      },
    ];
    final selectedVisual = MainTabIndex.toVisual(
      shellIndex: widget.shell.currentIndex,
      showDownloads: showDownloads,
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: widget.flattenTop
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(20)),
        border: widget.flattenTop
            ? null
            : Border(top: BorderSide(color: AppColors.border)),
        boxShadow: widget.flattenTop
            ? null
            : [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children:
            itemsList
                .map(
                  (e) => item(
                    itemsList.indexOf(e),
                    e["name"] as String,
                    e["icon"] as IconData,
                    e["active"] as IconData,
                    selectedVisual,
                    showDownloads,
                  ),
                )
                .toList(),
      ),
    );
  }

  Widget item(
    int visualIndex,
    String name,
    IconData icon,
    IconData activeIcon,
    int selectedVisual,
    bool showDownloads,
  ) {
    final isSelected = visualIndex == selectedVisual;
    final color = isSelected ? AppColors.ink : AppColors.secondaryText;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(visualIndex, showDownloads),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.xs,
          horizontal: AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? activeIcon : icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(name, style: AppTypography.label.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
