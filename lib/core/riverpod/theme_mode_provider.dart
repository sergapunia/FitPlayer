import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Ключ SharedPreferences: `system` | `light` | `dark`.
/// По умолчанию (первый запуск) — системная тема.
class ThemeModeSettings {
  static const key = 'themeMode';

  static ThemeMode load() {
    final raw = SharedService.pref.getString(key);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.system,
    };
  }

  static Future<void> save(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await SharedService.pref.setString(key, value);
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeModeSettings.load());

  Future<void> setMode(ThemeMode mode) async {
    await ThemeModeSettings.save(mode);
    state = mode;
  }

  /// Явный выбор светлой/тёмной (свитч в профиле).
  Future<void> setDark(bool isDark) =>
      setMode(isDark ? ThemeMode.dark : ThemeMode.light);
}
