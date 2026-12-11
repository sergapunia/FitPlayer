/// Индексы StatefulShell: Дом / Загрузки / Плейлист / Профиль.
class MainTabIndex {
  const MainTabIndex._();

  static const int yandex = 0;
  static const int local = 1;
  static const int playlist = 2;
  static const int profile = 3;

  static int toShell({
    required int visualIndex,
    required bool showDownloads,
  }) {
    if (showDownloads) return visualIndex;
    if (visualIndex <= 0) return yandex;
    return visualIndex + 1;
  }

  static int toVisual({
    required int shellIndex,
    required bool showDownloads,
  }) {
    if (showDownloads) return shellIndex;
    if (shellIndex <= yandex) return 0;
    if (shellIndex == local) return 0;
    return (shellIndex - 1).clamp(0, 2);
  }
}
