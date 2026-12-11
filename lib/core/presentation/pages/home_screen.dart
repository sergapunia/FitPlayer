import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/presentation/widgets/list_files_and_dir_widget.dart';
import 'package:fitplayer_flutter/core/riverpod/connectivity_provider.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/presentation/widgets/sort_direction_button.dart';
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
  Widget build(BuildContext context) {
    final state = ref.watch(yandexDiscState);
    final isOnline = ref.watch(isOnlineProvider);

    log("Is connect interner: $isOnline");
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: isOnline
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  folderTitle(),
                  backButton(state),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.ink,
                      onRefresh: () async {
                        await ref
                            .read(yandexDiscState.notifier)
                            .loadFiles(forceRefresh: true);
                      },
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: body(state),
                      ),
                    ),
                  ),
                ],
              )
            : AppEmptyState(
                icon: Icons.wifi_off_rounded,
                message:
                    'Отсутствует подключение к интернету.\nВы можете пользоваться только скачанными файлами',
              ),
      ),
    );
  }

  Widget body(YandexDiscState state) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(
          state.errorMessage!,
          style: AppTypography.caption.copyWith(color: AppColors.danger),
        ),
      );
    }
    if (state.files.isEmpty) {
      return const AppEmptyState(message: 'Папка пуста');
    }
    return const Column(
      children: [
        ListFilesAndDirWidget(),
        SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget backButton(YandexDiscState state) {
    final canGoBack = state.pathStack.isNotEmpty ||
        (state.currentPath != 'disk:/$baseFolderYandex/');
    if (!canGoBack) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page - 8,
        AppSpacing.xs,
        AppSpacing.page,
        0,
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: () {
              ref.read(yandexDiscState.notifier).goBack();
            },
            icon: const Icon(Icons.chevron_left_rounded),
            label: Text('Назад', style: AppTypography.buttonSecondary),
          ),
          const Spacer(),
          SortDirectionButton(
            descending: state.sortDescending,
            onPressed: () => ref.read(yandexDiscState.notifier).toggleSort(),
          ),
        ],
      ),
    );
  }

  Widget folderTitle() {
    final name = ref.read(yandexDiscState.notifier).getFolderName();
    // В корне LM заголовок не показываем.
    if (name == baseFolderYandex) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xs,
        AppSpacing.page,
        AppSpacing.sm,
      ),
      child: Text(name, style: AppTypography.h1),
    );
  }
}
