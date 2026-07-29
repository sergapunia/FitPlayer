import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/repository/public_playlist_repo.dart';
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
    final sortLabel = state.sort == PublicPlaylistSort.popular
        ? 'Сначала популярные'
        : 'Сначала новые';

    if (state.isRefreshing && state.playlists.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.playlists.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Не удалось загрузить\n${state.error}',
                textAlign: TextAlign.center,
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppPrimaryButton(
                label: 'Повторить',
                expanded: false,
                onPressed: () =>
                    ref.read(publicPlaylistsProvider.notifier).refresh(),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.xs,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () =>
                    ref.read(publicPlaylistsProvider.notifier).toggleSort(),
                borderRadius: AppRadii.pillRadius,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.softFill,
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        state.sort == PublicPlaylistSort.popular
                            ? Icons.trending_up
                            : Icons.schedule,
                        size: 16,
                        color: AppColors.ink,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        sortLabel,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Icon(
                        Icons.swap_vert,
                        size: 16,
                        color: AppColors.secondaryText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.ink,
            onRefresh: () =>
                ref.read(publicPlaylistsProvider.notifier).refresh(),
            child: state.playlists.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.25,
                      ),
                      const AppEmptyState(
                        icon: Icons.public,
                        message:
                            'Пока нет публичных плейлистов.\nСделайте свой публичным во вкладке «Мои».',
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.page,
                      vertical: AppSpacing.sm,
                    ),
                    itemCount:
                        state.playlists.length + (state.hasMore ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i >= state.playlists.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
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
          ),
        ),
      ],
    );
  }
}
