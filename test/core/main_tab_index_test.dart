import 'package:fitplayer_flutter/core/routes/main_tab_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('полный режим: визуальный индекс = shell', () {
    expect(
      MainTabIndex.toShell(visualIndex: 1, showDownloads: true),
      MainTabIndex.local,
    );
    expect(
      MainTabIndex.toVisual(shellIndex: 2, showDownloads: true),
      2,
    );
  });

  test('review: плейлист и профиль сдвигаются через скрытые загрузки', () {
    expect(
      MainTabIndex.toShell(visualIndex: 1, showDownloads: false),
      MainTabIndex.playlist,
    );
    expect(
      MainTabIndex.toShell(visualIndex: 2, showDownloads: false),
      MainTabIndex.profile,
    );
    expect(
      MainTabIndex.toVisual(shellIndex: MainTabIndex.playlist, showDownloads: false),
      1,
    );
    expect(
      MainTabIndex.toVisual(shellIndex: MainTabIndex.profile, showDownloads: false),
      2,
    );
  });

  test('review: если shell застрял на загрузках, подсветка дома', () {
    expect(
      MainTabIndex.toVisual(
        shellIndex: MainTabIndex.local,
        showDownloads: false,
      ),
      0,
    );
  });

  test('полный режим: дом-загрузки-плейлист-профиль 0..3', () {
    for (var i = 0; i <= 3; i++) {
      expect(MainTabIndex.toShell(visualIndex: i, showDownloads: true), i);
      expect(MainTabIndex.toVisual(shellIndex: i, showDownloads: true), i);
    }
  });
}
