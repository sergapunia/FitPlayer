import 'package:fitplayer_flutter/core/riverpod/is_active_downloading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CustomBottomBar extends ConsumerStatefulWidget {
  const CustomBottomBar({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _CustomBottomBarState();
}

class _CustomBottomBarState extends ConsumerState<CustomBottomBar> {
  int currentIndex = 0;
  void onTap(int index) {
    widget.shell.goBranch(index);
    currentIndex = index;
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDownloading = ref.watch(isDownloadingProvider);
    List<Map<String, dynamic>> itemsList = [
      {"name": "Дом", "icon": Icons.home},
      if (isDownloading) {"name": "Загрузки", "icon": Icons.download},
      {"name": "Плейлист", "icon": Icons.music_note},
      {"name": "Профиль", "icon": Icons.person},
    ];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        color: Colors.grey.withAlpha(50),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children:
            itemsList
                .map((e) => item(itemsList.indexOf(e), e["name"], e["icon"]))
                .toList(),
      ),
    );
  }

  Widget item(int index, String name, IconData icon) {
    bool isSelected = index == currentIndex;
    return GestureDetector(
      onTap: () {
        onTap(index);
      },
      child: Padding(
        padding: EdgeInsetsGeometry.symmetric(vertical: 8),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.orange : Colors.grey.withAlpha(200),
            ),
            Text(
              name,
              style: TextStyle(
                color: isSelected ? Colors.orange : Colors.grey.withAlpha(200),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
