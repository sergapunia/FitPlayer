import 'package:fitplayer_flutter/modules/yandex_disc/domain/repository/yandex_disk_api.dart';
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
  @override
  void initState() {
    super.initState();
    init();
  }

  bool isLoad = true;
  String? url;
  void init() async {
    url =
        (await YandexDiskAPI.shared.getDownloadUrl(
          path: widget.path,
        )).toString();
    if (mounted) {
      setState(() {
        isLoad = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return isLoad
        ? Center(child: CircularProgressIndicator())
        : url == null
        ? Center(child: Text("Ошибка загрузки файла"))
        : SfPdfViewer.network(url!);
  }
}
