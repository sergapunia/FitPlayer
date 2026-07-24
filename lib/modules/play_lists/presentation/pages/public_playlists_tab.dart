import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/public_playlist_tile.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/public_playlists_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PublicPlaylistsTab extends ConsumerStatefulWidget {
  const PublicPlaylistsTab({super.key});

  @override
  ConsumerState<PublicPlaylistsTab> createState() => _PublicPlaylistsTabState();
}

class _PublicPlaylistsTabState extends ConsumerState<PublicPlaylistsTab> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      ref.read(publicPlaylistsProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(publicPlaylistsProvider);

    if (state.isRefreshing && state.playlists.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.playlists.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Не удалось загрузить\n${state.error}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () =>
                    ref.read(publicPlaylistsProvider.notifier).refresh(),
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(publicPlaylistsProvider.notifier).refresh(),
      child: state.playlists.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                Icon(Icons.public, size: 40, color: Colors.grey.withAlpha(180)),
                const SizedBox(height: 8),
                Text(
                  'Пока нет публичных плейлистов.\nСделайте свой публичным во вкладке «Мои».',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.withAlpha(200)),
                ),
              ],
            )
          : ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              itemCount: state.playlists.length + (state.hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= state.playlists.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: state.isLoadingMore
                          ? const CircularProgressIndicator()
                          : const SizedBox.shrink(),
                    ),
                  );
                }
                return PublicPlaylistTile(play: state.playlists[i]);
              },
            ),
    );
  }
}
