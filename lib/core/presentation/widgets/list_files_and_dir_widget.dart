import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/item_element_files.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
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
    YandexDiscState state = ref.watch(yandexDiscState);
    LocalFilesState localState = ref.watch(localFilesProvider);
    List<DiskResource> files = state.files;
    return Column(
      children:
          files.map((file) {
            return ItemElementFiles(
              item: file,
              index: state.files.indexOf(file),
              playAudios: (i) {
                ref
                    .read(audioPlayerProvider.notifier)
                    .playAudiosForYandexDir(state.files, i);
              },
            );
          }).toList(),
    );
  }
}
