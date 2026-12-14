import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_typography.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/track_cover_thumb.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_program_cover_service.dart';
import 'package:flutter/material.dart';

/// Превью плейлиста: название и иконки лежат на картинке.
class PlaylistCoverCard extends StatelessWidget {
  const PlaylistCoverCard({
    super.key,
    required this.play,
    required this.onTap,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.footer,
    this.coverService = const PlaylistProgramCoverService(),
    this.height = 156,
    this.radius = 18,
  });

  final PlaylistModel play;
  final VoidCallback onTap;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? footer;
  final PlaylistProgramCoverService coverService;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cover = coverService.resolve(play);
    final br = BorderRadius.circular(radius);
    final programName = cover?.programName;

    return Material(
      color: AppColors.softFill,
      borderRadius: br,
      child: InkWell(
        onTap: onTap,
        borderRadius: br,
        child: ClipRRect(
          borderRadius: br,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _Cover(
                  play: play,
                  folderPath: cover?.folderDiskPath,
                  programName: programName,
                  radius: radius,
                ),
                const _TopScrim(),
                Positioned(
                  top: AppSpacing.sm,
                  left: AppSpacing.md,
                  right: AppSpacing.sm,
                  child: Row(
                    children: [
                      if (leading != null) ...[
                        leading!,
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.h3.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                shadows: const [
                                  Shadow(
                                    color: Colors.black54,
                                    offset: Offset(0, 1),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                          ],
                        ),
                      ),
                      ...actions,
                    ],
                  ),
                ),
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xl,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x00000000),
                          Color(0xCC000000),
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            programName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.h3.copyWith(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  offset: Offset(0, 1),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (footer != null) footer!,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopScrim extends StatelessWidget {
  const _TopScrim();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        height: 72,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xB3000000),
                Color(0x00000000),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.play,
    required this.folderPath,
    required this.programName,
    required this.radius,
  });

  final PlaylistModel play;
  final String? folderPath;
  final String? programName;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (folderPath == null || folderPath!.isEmpty) {
      return const ColoredBox(
        color: Color(0xFF2A2A2A),
        child: Center(
          child: Icon(Icons.queue_music_rounded, size: 36, color: Colors.white70),
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, constraints) {
        final size = constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return TrackCoverThumb(
          resourcePath: folderPath!,
          fileName: programName ?? play.name,
          isDirectory: true,
          size: size,
          borderRadius: BorderRadius.circular(radius),
          reloadToken: play.updatedAtMs,
        );
      },
    );
  }
}

class PlaylistCoverIconButton extends StatelessWidget {
  const PlaylistCoverIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.color = Colors.white,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      onPressed: onPressed,
      icon: Icon(icon, color: color, size: 22),
    );
  }
}
