import 'package:fitplayer_flutter/core/presentation/pages/dont_avalaible_body.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/modules/audio_player/riverpod/audio_player_service.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/item_local_file.dart';
import 'package:fitplayer_flutter/modules/media_service/riverpod/local_files_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

class LocalFilesView extends ConsumerWidget {
  LocalFilesView({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(localFilesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          state.currentPath.isEmpty
              ? 'Downloads'
              : p.basename(state.currentPath),
        ),
        leading:
            state.pathStack.isNotEmpty
                ? IconButton(
                  icon: Icon(Icons.arrow_back),
                  onPressed: () {
                    ref.read(localFilesProvider.notifier).goBack();
                  },
                )
                : null,
      ),
      body:
          state.isLoad
              ? Center(child: CircularProgressIndicator())
              : state.files.isEmpty
              ? Center(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.download,
                      color: Colors.grey.withAlpha(200),
                      size: 35,
                    ),
                    Text(
                      "У вас нет скачанных файлов",
                      style: TextStyle(color: Colors.grey.withAlpha(200)),
                    ),
                  ],
                ),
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
    );
  }
}
