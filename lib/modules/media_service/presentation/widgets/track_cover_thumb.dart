import 'dart:async';
import 'dart:typed_data';

import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/cover_art_cache.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/yandex_preview_image.dart';
import 'package:flutter/material.dart';

/// Квадратный превью.
/// Аудио / MUSIC-папка: лоадер → ID3 (без preview видео).
/// Остальное: preview / картинка в папке.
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
    this.reloadToken = 0,
  });

  final String resourcePath;
  final String fileName;
  final bool isDirectory;
  final double size;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;
  /// Превью релиза (видео/pdf) — не для аудио и MUSIC-папок.
  final String? fallbackPreview;
  final String? localFilePath;
  /// Смена токена (pull-to-refresh) перезапускает загрузку.
  final int reloadToken;

  @override
  State<TrackCoverThumb> createState() => _TrackCoverThumbState();
}

class _TrackCoverThumbState extends State<TrackCoverThumb> {
  static const _audioExt = ['.mp3', '.m4a', '.flac', '.wav', '.aac', '.ogg'];

  String? _url;
  Uint8List? _bytes;
  bool _loading = true;
  int _loadGen = 0;

  bool get _isAudio {
    if (widget.isDirectory) return false;
    final n = widget.fileName.toLowerCase();
    return _audioExt.any(n.endsWith);
  }

  bool get _isMusicFolder =>
      widget.isDirectory && CoverArtCache.isMusicFolderName(widget.fileName);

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
        oldWidget.localFilePath != widget.localFilePath ||
        oldWidget.reloadToken != widget.reloadToken) {
      _load();
    }
  }

  Future<void> _load() async {
    final gen = ++_loadGen;

    // 1) Готовый preview (не аудио и не MUSIC-папка).
    if (!_isAudio &&
        !_isMusicFolder &&
        widget.fallbackPreview != null &&
        widget.fallbackPreview!.isNotEmpty) {
      if (mounted && gen == _loadGen) {
        setState(() {
          _url = widget.fallbackPreview;
          _bytes = null;
          _loading = false;
        });
      }
      return;
    }

    if (mounted && gen == _loadGen) {
      setState(() {
        _url = null;
        _bytes = null;
        _loading = true;
      });
    }

    // 2) Локальные метаданные файла.
    if (widget.localFilePath != null && widget.localFilePath!.isNotEmpty) {
      final embedded = await CoverArtCache.instance.tryEmbeddedLocal(
        widget.localFilePath!,
      );
      if (!mounted || gen != _loadGen) return;
      if (embedded?.bytes != null) {
        setState(() {
          _bytes = embedded!.bytes;
          _url = null;
          _loading = false;
        });
        return;
      }
    }

    if (!widget.resourcePath.startsWith('disk:')) {
      if (mounted && gen == _loadGen) setState(() => _loading = false);
      return;
    }

    // 3) MUSIC-папка — ID3 первого трека.
    if (_isMusicFolder) {
      Future<void>.delayed(const Duration(seconds: 25), () {
        if (!mounted || gen != _loadGen) return;
        if (_loading && _bytes == null) {
          setState(() => _loading = false);
        }
      });
      try {
        final art = await CoverArtCache.instance.tryMusicFolderCover(
          widget.resourcePath,
        );
        if (!mounted || gen != _loadGen) return;
        if (art?.bytes != null) {
          setState(() {
            _bytes = art!.bytes;
            _url = null;
            _loading = false;
          });
        } else {
          setState(() => _loading = false);
        }
      } catch (_) {
        if (mounted && gen == _loadGen) setState(() => _loading = false);
      }
      return;
    }

    // 4) Папки / видео / pdf — картинка в папке.
    if (!_isAudio) {
      for (var attempt = 0; attempt < 4; attempt++) {
        final art = await CoverArtCache.instance.coverFast(
          resourcePath: widget.resourcePath,
          fileName: widget.fileName,
          isDirectory: widget.isDirectory,
          fallbackPreview: widget.fallbackPreview,
        );
        if (!mounted || gen != _loadGen) return;
        if (art != null && art.hasImage) {
          setState(() {
            _url = art.networkUrl;
            _bytes = art.bytes;
            _loading = false;
          });
          return;
        }
        if (attempt < 3) {
          await Future<void>.delayed(
            Duration(milliseconds: 700 * (1 << attempt)),
          );
          if (!mounted || gen != _loadGen) return;
        }
      }
      if (mounted && gen == _loadGen) setState(() => _loading = false);
      return;
    }

    // 5) Аудио на Диске — только ID3.
    Future<void>.delayed(const Duration(seconds: 25), () {
      if (!mounted || gen != _loadGen) return;
      if (_loading && _bytes == null) {
        setState(() => _loading = false);
      }
    });

    try {
      final remote = await CoverArtCache.instance.tryEmbeddedRemote(
        widget.resourcePath,
      );
      if (!mounted || gen != _loadGen) return;
      if (remote?.bytes != null) {
        setState(() {
          _bytes = remote!.bytes;
          _url = null;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted && gen == _loadGen) setState(() => _loading = false);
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
      widget.isDirectory
          ? (_isMusicFolder
              ? Icons.music_note_rounded
              : Icons.folder_outlined)
          : widget.fallbackIcon,
      color: AppColors.secondaryText,
      size: widget.size * 0.45,
    );
  }
}
