import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';

/// Круговой индикатор паузы между треками + оставшееся время.
class InterTrackDelayRing extends StatelessWidget {
  const InterTrackDelayRing({
    super.key,
    required this.progress,
    required this.remaining,
    this.size = 44,
    this.strokeWidth = 3,
    this.onPrimary = false,
  });

  /// 1 → 0 по мере убывания.
  final double progress;
  final Duration remaining;
  final double size;
  final double strokeWidth;
  final bool onPrimary;

  @override
  Widget build(BuildContext context) {
    final fg = onPrimary ? AppColors.onPrimary : AppColors.ink;
    final bg = onPrimary ? const Color(0x33FFFFFF) : AppColors.softFill;
    final isLarge = size >= 120;
    final text = onPrimary
        ? AppTypography.caption.copyWith(
            color: AppColors.onPrimary,
            fontWeight: FontWeight.w700,
            fontSize: isLarge ? 36 : 10,
            height: 1,
          )
        : AppTypography.caption.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: isLarge ? 40 : (size < 56 ? 10 : 16),
            color: AppColors.ink,
            height: 1,
          );

    // Кольцо рисуем с внутренним отступом, чтобы цифры не прилипали к дуге.
    final ringInset = isLarge ? size * 0.12 : 0.0;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(ringInset),
              child: CircularProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                strokeWidth: strokeWidth,
                color: fg,
                backgroundColor: bg,
                strokeCap: StrokeCap.round,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isLarge ? size * 0.28 : 4),
            child: Text(_fmt(remaining), style: text, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final total = d.inSeconds.clamp(0, 99 * 60);
    if (total >= 60) {
      final m = total ~/ 60;
      final s = total % 60;
      return '$m:${s.toString().padLeft(2, '0')}';
    }
    return '$totalс';
  }
}
