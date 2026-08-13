import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/sort_direction_button.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LocalFilesView extends ConsumerWidget {
  const LocalFilesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(localFilesProvider);
    final folderName = ref.read(localFilesProvider.notifier).getFolderName();
    final showNav =
        state.pathStack.isNotEmpty || state.currentPath.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (folderName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.xs,
                  AppSpacing.page,
                  AppSpacing.sm,
                ),
                child: Text(folderName, style: AppTypography.h1),
              ),
            if (showNav)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page - 8,
                  AppSpacing.xs,
                  AppSpacing.page,
                  0,
                ),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        ref.read(localFilesProvider.notifier).goBack();
                      },
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: Text(
                        'Назад',
                        style: AppTypography.buttonSecondary,
                      ),
                    ),
                    const Spacer(),
                    SortDirectionButton(
                      descending: state.sortDescending,
                      onPressed: () =>
                          ref.read(localFilesProvider.notifier).toggleSort(),
                    ),
                  ],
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
      ),
    );
  }
}
