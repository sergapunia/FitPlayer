import 'dart:typed_data';

import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/yandex_preview_image.dart';
import 'package:flutter/material.dart';

/// Квадратный превью: сразу fallback, локальные метаданные — апгрейд без блокировки.
class TrackCoverThumb extends StatefulWidget {
  const TrackCoverThumb({
    super.key,
    required this.resourcePath,
    required this.fileName,
    this.isDirectory = false,
    this.size = 44,
    this.borderRadius,
    this.fallbackIcon = Icons.music_note_rounded,
    this.fallbackPreview,
    this.localFilePath,
  });

  final String resourcePath;
  final String fileName;
  final bool isDirectory;
  final double size;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;
  /// Превью релиза (видео/pdf) — показывается сразу.
  final String? fallbackPreview;
  final String? localFilePath;

  @override
  State<TrackCoverThumb> createState() => _TrackCoverThumbState();
}

class _TrackCoverThumbState extends State<TrackCoverThumb> {
  String? _url;
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TrackCoverThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resourcePath != widget.resourcePath ||
        oldWidget.fallbackPreview != widget.fallbackPreview ||
        oldWidget.localFilePath != widget.localFilePath) {
      _load();
    }
  }

  Future<void> _load() async {
    // 1) Мгновенно показать готовый preview (видео/pdf).
    if (widget.fallbackPreview != null && widget.fallbackPreview!.isNotEmpty) {
      if (mounted) {
        setState(() {
          _url = widget.fallbackPreview;
          _bytes = null;
          _loading = false;
        });
      }
    } else {
      if (mounted) setState(() => _loading = true);
    }

    // 2) Локальные метаданные (быстро, без сети).
    if (widget.localFilePath != null && widget.localFilePath!.isNotEmpty) {
      final embedded = await CoverArtCache.instance.tryEmbeddedLocal(
        widget.localFilePath!,
      );
      if (!mounted) return;
      if (embedded?.bytes != null) {
        setState(() {
          _bytes = embedded!.bytes;
          _url = null;
          _loading = false;
        });
        return;
      }
    }

    // 3) Если fallback не было — добрать сетевой cover папки (только disk:/).
    if (_url == null &&
        _bytes == null &&
        widget.resourcePath.startsWith('disk:')) {
      final art = await CoverArtCache.instance.coverFast(
        resourcePath: widget.resourcePath,
        fileName: widget.fileName,
        isDirectory: widget.isDirectory,
        fallbackPreview: widget.fallbackPreview,
      );
      if (!mounted) return;
      setState(() {
        _url = art?.networkUrl;
        _bytes = art?.bytes;
        _loading = false;
      });
    } else if (_url == null && _bytes == null) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? BorderRadius.circular(12);
    Widget child;
    if (_bytes != null && _bytes!.isNotEmpty) {
      child = Image.memory(
        _bytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else if (_url != null && _url!.isNotEmpty) {
      child = YandexPreviewImage(url: _url!, fallback: _fallback());
    } else if (_loading) {
      child = const Center(
        child: SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 1.5),
        ),
      );
    } else {
      child = _fallback();
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: AppColors.softFill,
        borderRadius: radius,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _fallback() {
    return Icon(
      widget.isDirectory ? Icons.folder_outlined : widget.fallbackIcon,
      color: AppColors.secondaryText,
      size: widget.size * 0.45,
    );
  }
}
