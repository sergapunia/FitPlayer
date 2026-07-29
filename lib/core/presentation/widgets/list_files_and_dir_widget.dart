import 'package:fitplayer_flutter/core/presentation/widgets/item_element_files.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ListFilesAndDirWidget extends ConsumerStatefulWidget {
  const ListFilesAndDirWidget({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ListFilesAndDirWidgetState();
}

class _ListFilesAndDirWidgetState extends ConsumerState<ListFilesAndDirWidget> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(yandexDiscState);
    final files = state.files;
    return Column(
      children:
          files.map((file) {
            final i = state.files.indexOf(file);
            return ItemElementFiles(
              key: ValueKey(file.path),
              item: file,
              index: i,
              playAudios: (tappedIndex) {
                ref
                    .read(audioPlayerProvider.notifier)
                    .playAudiosForYandexDir(state.files, tappedIndex);
              },
            );
          }).toList(),
    );
  }
}
