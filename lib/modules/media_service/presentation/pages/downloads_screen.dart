import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LocalFilesView extends ConsumerWidget {
  const LocalFilesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(localFilesProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          if (state.pathStack.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Назад',
                onPressed: () {
                  ref.read(localFilesProvider.notifier).goBack();
                },
              ),
            ),
          Expanded(
            child: state.isLoad && state.files.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.files.isEmpty
                    ? const AppEmptyState(
                        icon: Icons.download_outlined,
                        message: 'У вас нет скачанных файлов',
                      )
                    : ListView.builder(
                        itemCount: state.files.length,
                        itemBuilder: (context, index) {
                          final item = state.files[index];
                          return ItemLocalFile(
                            file: item,
                            playAudioCallback: () {
                              ref
                                  .read(audioPlayerProvider.notifier)
                                  .playAudiosForLocalDir(state.files, index);
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
