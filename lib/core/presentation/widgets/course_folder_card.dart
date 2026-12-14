import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_colors.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_spacing.dart';
import 'package:fitplayer_flutter/core/ui_kit/app_typography.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/track_cover_thumb.dart';
import 'package:flutter/material.dart';

class CourseFolderCard extends StatelessWidget {
  const CourseFolderCard({
    super.key,
    required this.folder,
    required this.onTap,
    this.height = 130,
    this.radius = 18,
    this.reloadToken = 0,
  });

  final DiskResource folder;
  final VoidCallback onTap;
  final double height;
  final double radius;
  final int reloadToken;

  @override
  Widget build(BuildContext context) {
    final title = PathService.nameWithoutExtension(folder.name);
    final br = BorderRadius.circular(radius);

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
                  folder: folder,
                  radius: radius,
                  reloadToken: reloadToken,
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
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.h3.copyWith(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        shadows: [
                          Shadow(
                            color: Colors.black54,
                            offset: Offset(0, 1),
                            blurRadius: 4,
                          ),
                        ],
                      ),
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

class _Cover extends StatelessWidget {
  const _Cover({
    required this.folder,
    required this.radius,
    required this.reloadToken,
  });
  final DiskResource folder;
  final double radius;
  final int reloadToken;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final size = constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return TrackCoverThumb(
          resourcePath: folder.path,
          fileName: folder.name,
          isDirectory: true,
          size: size,
          borderRadius: BorderRadius.circular(radius),
          fallbackPreview: folder.preview,
          reloadToken: reloadToken,
        );
      },
    );
  }
}
