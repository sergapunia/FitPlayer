import 'package:flutter/material.dart';

/// Спортивный градиент карточки тарифа.
class PremiumPlanLook {
  const PremiumPlanLook({
    required this.colors,
    required this.glow,
  });

  final List<Color> colors;
  final Color glow;

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
        stops: const [0.0, 0.55, 1.0],
      );

  static PremiumPlanLook forIndex(int index) {
    const palettes = [
      PremiumPlanLook(
        colors: [
          Color(0xFF071428),
          Color(0xFF1250E8),
          Color(0xFF1FE0FF),
        ],
        glow: Color(0xFF1FE0FF),
      ),
      PremiumPlanLook(
        colors: [
          Color(0xFF2A0A00),
          Color(0xFFFF3D00),
          Color(0xFFFFC107),
        ],
        glow: Color(0xFFFF8A00),
      ),
      PremiumPlanLook(
        colors: [
          Color(0xFF04160C),
          Color(0xFF0B8F3A),
          Color(0xFFD4FF2A),
        ],
        glow: Color(0xFFD4FF2A),
      ),
    ];
    return palettes[index % palettes.length];
  }
}
