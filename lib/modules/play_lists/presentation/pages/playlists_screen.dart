import 'package:fitplayer_flutter/core/constants/const_extensions.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/presentation/pages/dont_avalaible_body.dart';
import 'package:fitplayer_flutter/core/riverpod/is_visible_premium_provider.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/models/local_file_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/dialog_add_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/playlist_widget.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../media_service/domain/use_case/downloader_use_case.dart.dart';

class PlaylistsScreen extends ConsumerStatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _PlaylistsScreenState();
}

class _PlaylistsScreenState extends ConsumerState<PlaylistsScreen> {
  @override
  Widget build(BuildContext context) {
    PlaylistsState state = ref.watch(playlistProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Плейлисты'),
        actions: [
          IconButton(
            onPressed: () async {
              ref.read(playlistProvider.notifier).init();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
          ),
        ],
      ),
      body:
          state.isLoad
              ? loadBody()
              : state.playlists.isEmpty
              ? emptyBody()
              : body(state),
    );
  }

  Widget addPlaylistButton() {
    return ElevatedButton(
      onPressed: () {
        DialogService.showMyDialog(context, (dContext)=>DialogAddPlaylist());
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "Добавить плейлист",
            style: TextStyle(color: Colors.orange.shade700),
          ),
          Icon(Icons.add, color: Colors.orange.shade700),
        ],
      ),
    );
  }

  Widget body(PlaylistsState state) {
    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      itemCount: state.playlists.length,
      itemBuilder: (context, i) {
        return PlaylistWidget(play: state.playlists[i], index: i);
      },
    );
  }

  Widget loadBody() {
    return Center(child: CircularProgressIndicator());
  }

  Widget emptyBody() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.playlist_add, color: Colors.grey.withAlpha(200), size: 35),
          Text(
            "У вас пока нет плейлистов.\nДавайте их создадим!",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.withAlpha(200)),
          ),
          addPlaylistButton(),
        ],
      ),
    );
  }
}
