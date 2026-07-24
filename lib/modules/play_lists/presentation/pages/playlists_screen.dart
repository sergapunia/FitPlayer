import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/pages/public_playlists_tab.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/dialog_add_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/playlist_widget.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlaylistsScreen extends ConsumerStatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _PlaylistsScreenState();
}

class _PlaylistsScreenState extends ConsumerState<PlaylistsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Плейлисты'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Мои'),
            Tab(text: 'Публичные'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () async {
              if (_tabs.index == 0) {
                await ref.read(playlistProvider.notifier).init();
              } else {
                await ref.read(publicPlaylistsProvider.notifier).refresh();
              }
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _MyPlaylistsTab(),
          const PublicPlaylistsTab(),
        ],
      ),
    );
  }
}

class _MyPlaylistsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playlistProvider);
    if (state.isLoad) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.playlists.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.playlist_add, color: Colors.grey.withAlpha(200), size: 35),
            Text(
              'У вас пока нет плейлистов.\nДавайте их создадим!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.withAlpha(200)),
            ),
            ElevatedButton(
              onPressed: () {
                DialogService.showMyDialog(
                  context,
                  (dContext) => const DialogAddPlaylist(),
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Добавить плейлист',
                    style: TextStyle(color: Colors.orange.shade700),
                  ),
                  Icon(Icons.add, color: Colors.orange.shade700),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(playlistProvider.notifier).init(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        itemCount: state.playlists.length + 1,
        itemBuilder: (context, i) {
          if (i == state.playlists.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: ElevatedButton(
                  onPressed: () {
                    DialogService.showMyDialog(
                      context,
                      (dContext) => const DialogAddPlaylist(),
                    );
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Добавить плейлист',
                        style: TextStyle(color: Colors.orange.shade700),
                      ),
                      Icon(Icons.add, color: Colors.orange.shade700),
                    ],
                  ),
                ),
              ),
            );
          }
          return PlaylistWidget(play: state.playlists[i], index: i);
        },
      ),
    );
  }
}
