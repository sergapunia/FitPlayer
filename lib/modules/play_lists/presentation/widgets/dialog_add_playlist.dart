import 'package:fitplayer_flutter/core/presentation/widgets/my_input_widget.dart';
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
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MyInputWidget(controller: nameController, title: "Название"),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: Text(
            "Отмена",
            style: TextStyle(color: Colors.grey.withAlpha(200)),
          ),
        ),
        IconButton(
          onPressed: () {
            if (nameController.text.isNotEmpty) {
              ref
                  .read(playlistProvider.notifier)
                  .addNewPlaylist(nameController.text);
              Navigator.pop(context);
            }
          },
          icon: Icon(Icons.add, color: Colors.orange.shade700),
        ),
      ],
    );
  }
}
