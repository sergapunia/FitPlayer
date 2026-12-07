import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:flutter/material.dart';

class YandexPreviewImage extends StatefulWidget {
  const YandexPreviewImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.fallback,
  });

  final String url;
  final BoxFit fit;
  final Widget? fallback;

  @override
  State<YandexPreviewImage> createState() => _YandexPreviewImageState();
}

class _YandexPreviewImageState extends State<YandexPreviewImage> {
  static const _mapper = CloudPathMapper();

  bool _useAuth = true;
  bool _failed = false;

  bool get _authRequired => _mapper.isMailCloudUrl(widget.url);

  @override
  void didUpdateWidget(covariant YandexPreviewImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _useAuth = true;
      _failed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return widget.fallback ??
          Icon(Icons.music_note_rounded, color: AppColors.secondaryText);
    }

    final headers = _useAuth
        ? CloudStorageRepository.shared.previewHeadersForUrl(widget.url)
        : null;
    return Image.network(
      widget.url,
      fit: widget.fit,
      headers: headers,
      errorBuilder: (_, error, __) {
        if (_useAuth && !_authRequired) {
          log(
            'Preview with auth failed, retry without: ${widget.url} ($error)',
            name: 'cover',
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _useAuth = false);
          });
          return const SizedBox.shrink();
        }
        log('Preview load failed: ${widget.url} ($error)', name: 'cover');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _failed = true);
        });
        return widget.fallback ??
            Icon(Icons.music_note_rounded, color: AppColors.secondaryText);
      },
    );
  }
}
