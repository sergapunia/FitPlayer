import 'package:fitplayer_flutter/core/ui_kit/app_palette.dart';
import 'package:flutter/material.dart';

/// Активная палитра Soft UI. Значения зависят от текущей темы
/// (обновляются через [apply]).
abstract final class AppColors {
  static AppPalette _active = AppPalette.light;

  static AppPalette get palette => _active;

  static void apply(Brightness brightness) {
    _active = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  }

  static void applyPalette(AppPalette palette) {
    _active = palette;
  }

  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }

  static Color get background => _active.background;
  static Color get surface => _active.surface;
  static Color get ink => _active.ink;
  static Color get secondaryText => _active.secondaryText;
  static Color get softFill => _active.softFill;
  static Color get border => _active.border;
  static Color get primary => _active.primary;
  static Color get onPrimary => _active.onPrimary;
  static Color get danger => _active.danger;
  static Color get success => _active.success;
  static Color get waveformActive => _active.waveformActive;
  static Color get waveformIdle => _active.waveformIdle;
  static Color get shadow => _active.shadow;
  static Color get miniPlayer => _active.miniPlayer;
  static Color get onMiniPlayer => _active.onMiniPlayer;
  static Color get onMiniPlayerMuted => _active.onMiniPlayerMuted;
}
