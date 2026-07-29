import 'package:flutter/material.dart';

/// Палитра Soft UI (светлая / тёмная).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.ink,
    required this.secondaryText,
    required this.softFill,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.danger,
    required this.success,
    required this.waveformActive,
    required this.waveformIdle,
    required this.shadow,
    required this.miniPlayer,
    required this.onMiniPlayer,
    required this.onMiniPlayerMuted,
  });

  final Color background;
  final Color surface;
  final Color ink;
  final Color secondaryText;
  final Color softFill;
  final Color border;
  final Color primary;
  final Color onPrimary;
  final Color danger;
  final Color success;
  final Color waveformActive;
  final Color waveformIdle;
  final Color shadow;
  /// Фон свёрнутого плеера (серо-синий Soft UI).
  final Color miniPlayer;
  final Color onMiniPlayer;
  final Color onMiniPlayerMuted;

  static const light = AppPalette(
    background: Color(0xFFF2F5F8),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF1A1A1A),
    secondaryText: Color(0xFF8E8E93),
    softFill: Color(0xFFE8ECF0),
    border: Color(0xFFE5E5EA),
    primary: Color(0xFF000000),
    onPrimary: Color(0xFFFFFFFF),
    danger: Color(0xFFE53935),
    success: Color(0xFF2E7D32),
    waveformActive: Color(0xFF1A1A1A),
    waveformIdle: Color(0xFFD1D5DB),
    shadow: Color(0x1A000000),
    miniPlayer: Color(0xFFD5DCE6),
    onMiniPlayer: Color(0xFF1A1A1A),
    onMiniPlayerMuted: Color(0xFF5C6570),
  );

  static const dark = AppPalette(
    background: Color(0xFF0E1114),
    surface: Color(0xFF1A1E24),
    ink: Color(0xFFF2F4F7),
    secondaryText: Color(0xFF9AA0A6),
    softFill: Color(0xFF262B33),
    border: Color(0xFF323842),
    primary: Color(0xFFF2F4F7),
    onPrimary: Color(0xFF0E1114),
    danger: Color(0xFFEF5350),
    success: Color(0xFF66BB6A),
    waveformActive: Color(0xFFF2F4F7),
    waveformIdle: Color(0xFF3A414B),
    shadow: Color(0x66000000),
    miniPlayer: Color(0xFF2A3140),
    onMiniPlayer: Color(0xFFF2F4F7),
    onMiniPlayerMuted: Color(0xFFA8B0BC),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? ink,
    Color? secondaryText,
    Color? softFill,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? danger,
    Color? success,
    Color? waveformActive,
    Color? waveformIdle,
    Color? shadow,
    Color? miniPlayer,
    Color? onMiniPlayer,
    Color? onMiniPlayerMuted,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      secondaryText: secondaryText ?? this.secondaryText,
      softFill: softFill ?? this.softFill,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      danger: danger ?? this.danger,
      success: success ?? this.success,
      waveformActive: waveformActive ?? this.waveformActive,
      waveformIdle: waveformIdle ?? this.waveformIdle,
      shadow: shadow ?? this.shadow,
      miniPlayer: miniPlayer ?? this.miniPlayer,
      onMiniPlayer: onMiniPlayer ?? this.onMiniPlayer,
      onMiniPlayerMuted: onMiniPlayerMuted ?? this.onMiniPlayerMuted,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      softFill: Color.lerp(softFill, other.softFill, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      success: Color.lerp(success, other.success, t)!,
      waveformActive: Color.lerp(waveformActive, other.waveformActive, t)!,
      waveformIdle: Color.lerp(waveformIdle, other.waveformIdle, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      miniPlayer: Color.lerp(miniPlayer, other.miniPlayer, t)!,
      onMiniPlayer: Color.lerp(onMiniPlayer, other.onMiniPlayer, t)!,
      onMiniPlayerMuted:
          Color.lerp(onMiniPlayerMuted, other.onMiniPlayerMuted, t)!,
    );
  }
}
