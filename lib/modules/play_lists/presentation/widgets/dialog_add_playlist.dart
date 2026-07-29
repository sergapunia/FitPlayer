import 'package:fitplayer_flutter/core/presentation/widgets/my_input_widget.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DialogAddPlaylist extends ConsumerStatefulWidget {
  const DialogAddPlaylist({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _DialogAddPlaylistState();
}

class _DialogAddPlaylistState extends ConsumerState<DialogAddPlaylist> {
  TextEditingController nameController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Новый плейлист',
      content: MyInputWidget(controller: nameController, title: 'Название'),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Добавить',
          icon: Icons.add,
          expanded: false,
          onPressed: () {
            if (nameController.text.isNotEmpty) {
              ref
                  .read(playlistProvider.notifier)
                  .addNewPlaylist(nameController.text);
              Navigator.pop(context);
            }
          },
        ),
      ],
    );
  }
}
