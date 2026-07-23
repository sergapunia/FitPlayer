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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withAlpha(50),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          for (final entry in state.entries)
            itemProgress(entry.key, entry.value),
        ],
      ),
    );
  }

  Widget itemProgress(String fileName, DownloadProgress progress) {
    final percent = (progress.progress * 100).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(fileName, overflow: TextOverflow.ellipsis)),
          SizedBox(
            width: 120,
            child: LinearProgressIndicator(
              minHeight: 8,
              borderRadius: BorderRadius.circular(24),
              value: progress.progress.clamp(0.0, 1.0),
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                progress.done ? Colors.green : Colors.blue,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Проценты
          Text(
            progress.done ? '100%' : '$percent%',
            style: TextStyle(
              color: progress.done ? Colors.green : Colors.black,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
