import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:flutter/material.dart';

abstract final class AppShadows {
  static List<BoxShadow> get soft => [
        BoxShadow(
          color: AppColors.shadow,
          blurRadius: 24,
          offset: const Offset(0, 8),
          spreadRadius: 0,
        ),
      ];

  static List<BoxShadow> get softSm => [
        BoxShadow(
          color: AppColors.shadow,
          blurRadius: 12,
          offset: const Offset(0, 4),
          spreadRadius: 0,
        ),
      ];

  static List<BoxShadow> get art => [
        BoxShadow(
          color: const Color(0x22000000),
          blurRadius: 32,
          offset: const Offset(0, 12),
          spreadRadius: 0,
        ),
      ];
}
