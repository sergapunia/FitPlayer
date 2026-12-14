import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/presentation/widgets/playlist_cover_card.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/current_playlist_state.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/require_telegram_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlaylistWidget extends ConsumerStatefulWidget {
  const PlaylistWidget({super.key, required this.play, required this.index});
  final int index;
  final PlaylistModel play;

  @override
  ConsumerState<PlaylistWidget> createState() => _PlaylistWidgetState();
}

class _PlaylistWidgetState extends ConsumerState<PlaylistWidget> {
  void toPlaylist() {
    ref.read(currentPlaylistState.notifier).update((o) => widget.play);
    toOnlyPlaylistScreen(context);
  }

  Future<void> _togglePublic(bool makePublic) async {
    final playlistId = widget.play.id;
    final notifier = ref.read(playlistProvider.notifier);

    if (makePublic) {
      final user = ref.read(userDataProvider);
      if (user == null || !user.hasTelegramNick) {
        final saved = await showRequireTelegramDialog(context);
        if (!saved) return;
        if (!mounted) {
          try {
            await notifier.setPlaylistPublic(playlistId, true);
          } catch (_) {}
          return;
        }
        final updated = ref.read(userDataProvider);
        if (updated == null || !updated.hasTelegramNick) return;
      }
    }

    try {
      await notifier.setPlaylistPublic(playlistId, makePublic);
      if (!mounted) return;
      AppSnack.show(
        context,
        makePublic
            ? 'Плейлист опубликован'
            : 'Плейлист скрыт из публичных',
      );
    } catch (e) {
      if (!mounted) return;
      AppSnack.show(
        context,
        e.toString().replaceFirst('Bad state: ', ''),
      );
    }
  }

  Future<void> _delete() async {
    await ref.read(playlistProvider.notifier).removePlaylist(widget.play.id);
  }

  @override
  Widget build(BuildContext context) {
    final localCount =
        (ref.watch(playlistProvider).localFilesForPlay[widget.play.id] ?? [])
            .length;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PlaylistCoverCard(
        play: widget.play,
        onTap: toPlaylist,
        title: widget.play.name,
        leading: widget.play.isPublic
            ? const Icon(Icons.public, color: Colors.white, size: 18)
            : null,
        actions: [
          PlaylistCoverIconButton(
            tooltip: widget.play.isPublic
                ? 'Скрыть из публичных'
                : 'Сделать публичным',
            icon: widget.play.isPublic
                ? Icons.public_off_outlined
                : Icons.public_outlined,
            onPressed: () => _togglePublic(!widget.play.isPublic),
          ),
          PlaylistCoverIconButton(
            tooltip: 'Удалить',
            icon: Icons.delete_outline,
            color: const Color(0xFFFF8A80),
            onPressed: _delete,
          ),
        ],
        footer: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.list, color: Colors.white, size: 16),
            const SizedBox(width: 4),
            Text(
              '$localCount',
              style: AppTypography.caption.copyWith(color: Colors.white),
            ),
            if (widget.play.isPublic) ...[
              const SizedBox(width: AppSpacing.sm),
              const Icon(Icons.favorite_border, size: 16, color: Colors.white),
              const SizedBox(width: 4),
              Text(
                '${widget.play.likesCount}',
                style: AppTypography.caption.copyWith(color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
