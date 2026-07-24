import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:fitplayer_flutter/core/presentation/widgets/list_files_and_dir_widget.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/download_window_widget.dart';
import 'package:fitplayer_flutter/modules/yandex_disc/riverpod/yandex_disc_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();

    // WidgetsBinding.instance.addPersistentFrameCallback((_) {
    //   ref.read(yandexDiscState.notifier).init();
    // });
  }

  @override
  Widget build(BuildContext context) {
    YandexDiscState state = ref.watch(yandexDiscState);
    
    log("Is connect interner: $isConnectInterner");
    return Scaffold(
      body: SafeArea(
        child:
            isConnectInterner
                ? RefreshIndicator(
                  onRefresh: () async {
                    await ref.read(yandexDiscState.notifier).loadFiles();
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        
                        DownloadWindowWidget(),
                        folderTitle(),
                        backBotton(state),
                        body(state),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                )
                : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons
                            .signal_wifi_statusbar_connected_no_internet_4_sharp,
                        color: Colors.grey.withAlpha(100),
                        size: 30,
                      ),
                      Text(
                        "Отсутствует подключение к интернету.\nВы можете пользоваться только скачанными файлами",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.withAlpha(100)),
                      ),
                    ],
                  ),
                ),
      ),
    );
  }

  Widget body(YandexDiscState state) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (state.errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          state.errorMessage!,
          style: const TextStyle(color: Colors.red),
        ),
      );
    } else if (state.files.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: Text(
            'Папка пуста',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ),
      );
    } else {
      return ListFilesAndDirWidget();
    }
  }

  Widget backBotton(YandexDiscState state) {
    if (state.pathStack.isNotEmpty || (state.currentPath != 'disk:/$baseFolderYandex/')) {
      return Padding(
        padding: const EdgeInsets.only(left: 20, top: 10),
        child: TextButton.icon(
          onPressed: () {
            ref.read(yandexDiscState.notifier).goBack();
          },
          icon: const Icon(Icons.chevron_left),
          label: const Text('Назад'),
        ),
      );
    }
    return SizedBox.shrink();
  }

  Widget folderTitle() {
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, bottom: 8, top: 2),
      child: Text(
        ref.read(yandexDiscState.notifier).getFolderName(),
        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
      ),
    );
  }
}
