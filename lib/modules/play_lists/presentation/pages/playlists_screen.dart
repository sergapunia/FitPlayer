import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/pages/public_playlists_tab.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/dialog_add_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/playlist_widget.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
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
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Material(
            color: AppColors.background,
            child: TabBar(
              controller: _tabs,
              labelColor: AppColors.ink,
              unselectedLabelColor: AppColors.secondaryText,
              indicatorColor: AppColors.ink,
              tabs: const [
                Tab(text: 'Мои'),
                Tab(text: 'Публичные'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _MyPlaylistsTab(),
                const PublicPlaylistsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MyPlaylistsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playlistProvider);
    if (state.isLoad && state.playlists.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.playlists.isEmpty) {
      return AppEmptyState(
        icon: Icons.playlist_add,
        message: 'У вас пока нет плейлистов.\nДавайте их создадим!',
        action: AppPrimaryButton(
          label: 'Добавить плейлист',
          icon: Icons.add,
          expanded: false,
          onPressed: () {
            DialogService.showMyDialog(
              context,
              (dContext) => const DialogAddPlaylist(),
            );
          },
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.ink,
      onRefresh: () => ref.read(playlistProvider.notifier).init(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.page,
          vertical: AppSpacing.sm,
        ),
        itemCount: state.playlists.length + 1,
        itemBuilder: (context, i) {
          if (i == state.playlists.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: AppPrimaryButton(
                label: 'Добавить плейлист',
                icon: Icons.add,
                expanded: false,
                onPressed: () {
                  DialogService.showMyDialog(
                    context,
                    (dContext) => const DialogAddPlaylist(),
                  );
                },
              ),
            );
          }
          final play = state.playlists[i];
          return PlaylistWidget(
            key: ValueKey(play.id),
            play: play,
            index: i,
          );
        },
      ),
    );
  }
}
