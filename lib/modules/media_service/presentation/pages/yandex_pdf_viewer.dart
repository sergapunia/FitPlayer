import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class YandexPdfViewer extends ConsumerStatefulWidget {
  const YandexPdfViewer({super.key, required this.path});
  final String path;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _YandexPdfViewerState();
}

class _YandexPdfViewerState extends ConsumerState<YandexPdfViewer> {
  bool _loading = true;
  String? _url;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final uri = await CloudStorageRepository.shared.getDownloadUrl(path: widget.path);
      if (!mounted) return;
      setState(() {
        _url = uri.toString();
        _loading = false;
      });
    } catch (e, st) {
      log('PDF load failed: $e', name: 'pdf', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось открыть PDF';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('PDF'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.ink,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Text(_error!, style: AppTypography.bodyRegular),
                )
              : _url == null
                  ? const Center(child: Text('Ошибка загрузки файла'))
                  : SfPdfViewer.network(
                      _url!,
                      headers: CloudStorageRepository.shared
                          .authHeadersForUrl(_url!),
                      canShowPaginationDialog: false,
                    ),
    );
  }
}
