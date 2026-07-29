import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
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
          // Ник уже сохранён — публикуем даже если плитка успела размонтироваться.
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            makePublic
                ? 'Плейлист опубликован'
                : 'Плейлист скрыт из публичных',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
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

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: toPlaylist,
      child: Column(
        children: [
          Row(
            children: [
              if (widget.play.isPublic) ...[
                Icon(
                  Icons.public,
                  color: AppColors.secondaryText,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              Expanded(
                child: Text(
                  widget.play.name,
                  textAlign: TextAlign.center,
                  style: AppTypography.h1,
                ),
              ),
              IconButton(
                tooltip: widget.play.isPublic
                    ? 'Скрыть из публичных'
                    : 'Сделать публичным',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                onPressed: () => _togglePublic(!widget.play.isPublic),
                icon: Icon(
                  widget.play.isPublic
                      ? Icons.public_off_outlined
                      : Icons.public_outlined,
                  color: AppColors.secondaryText,
                  size: 22,
                ),
              ),
              IconButton(
                tooltip: 'Удалить',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                onPressed: _delete,
                icon: Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                  size: 22,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Icon(Icons.list, color: AppColors.secondaryText, size: 18),
              Text('$localCount', style: AppTypography.caption),
              if (widget.play.isPublic) ...[
                const SizedBox(width: AppSpacing.md),
                Icon(
                  Icons.favorite_border,
                  size: 18,
                  color: AppColors.secondaryText,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text('${widget.play.likesCount}', style: AppTypography.caption),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
