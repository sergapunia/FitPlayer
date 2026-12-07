import 'package:fitplayer_flutter/modules/cloud_storage/domain/models/cloud_provider_type.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';

class CloudSourceDot extends StatelessWidget {
  const CloudSourceDot({
    super.key,
    required this.provider,
    this.size = 8,
  });

  final CloudProviderType provider;
  final double size;

  static Color colorFor(CloudProviderType provider) {
    return switch (provider) {
      CloudProviderType.yandex => const Color(0xFFFF8A1F),
      CloudProviderType.mailCloud => const Color(0xFF29B6F6),
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(provider);
    return Tooltip(
      message: provider.displayName,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.85),
              blurRadius: 6,
              spreadRadius: 0.5,
            ),
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 12,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class CloudProviderSwitchButton extends StatelessWidget {
  const CloudProviderSwitchButton({
    super.key,
    required this.activeProvider,
    required this.forcedProvider,
    required this.onCycle,
  });

  final CloudProviderType activeProvider;
  final CloudProviderType? forcedProvider;
  final VoidCallback onCycle;

  @override
  Widget build(BuildContext context) {
    final isAuto = forcedProvider == null;
    final shown = forcedProvider ?? activeProvider;
    final color = CloudSourceDot.colorFor(shown);
    final label = isAuto ? 'A' : shown.shortLabel;

    return Tooltip(
      message: isAuto
          ? 'Авто: ${activeProvider.displayName} (нажмите, чтобы выбрать вручную)'
          : '${shown.displayName} (нажмите, чтобы переключить)',
      child: InkWell(
        onTap: onCycle,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: AppColors.softFill,
            border: Border.all(color: color.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 8,
                spreadRadius: 0,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudSourceDot(provider: shown, size: 7),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.caption.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
