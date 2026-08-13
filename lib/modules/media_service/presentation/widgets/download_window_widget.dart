import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/downloads_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DownloadWindowWidget extends ConsumerStatefulWidget {
  const DownloadWindowWidget({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _DownloadWindowWidgetState();
}

class _DownloadWindowWidgetState extends ConsumerState<DownloadWindowWidget> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(downloadProvider);

    if (state.isEmpty) {
      return const SizedBox();
    }
    return AppCard(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        children: [
          for (final entry in state.entries)
            itemProgress(entry.key, entry.value),
        ],
      ),
    );
  }

  Widget itemProgress(String key, DownloadProgress progress) {
    final percent = (progress.progress * 100).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              progress.displayName,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body,
            ),
          ),
          SizedBox(
            width: 100,
            child: LinearProgressIndicator(
              minHeight: 8,
              borderRadius: AppRadii.pillRadius,
              value: progress.progress.clamp(0.0, 1.0),
              backgroundColor: AppColors.softFill,
              valueColor: AlwaysStoppedAnimation<Color>(
                progress.done ? AppColors.ink : AppColors.secondaryText,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: 52,
            child: Text(
              progress.done ? '100%' : '$percent%',
              textAlign: TextAlign.right,
              style: AppTypography.caption.copyWith(
                color: progress.done ? AppColors.ink : AppColors.secondaryText,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Отменить',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: () =>
                ref.read(downloadProvider.notifier).cancelDownload(key),
            icon: Icon(
              Icons.close_rounded,
              color: AppColors.danger,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}
