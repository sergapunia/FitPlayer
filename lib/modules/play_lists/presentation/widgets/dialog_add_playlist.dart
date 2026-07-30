import 'package:fitplayer_flutter/core/presentation/widgets/my_input_widget.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DialogAddPlaylist extends ConsumerStatefulWidget {
  const DialogAddPlaylist({super.key});

  @override
  ConsumerState<DialogAddPlaylist> createState() => _DialogAddPlaylistState();
}

class _DialogAddPlaylistState extends ConsumerState<DialogAddPlaylist> {
  final TextEditingController nameController = TextEditingController();
  bool _busy = false;

  Future<void> _add() async {
    final name = nameController.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    final playlistNotifier = ref.read(playlistProvider.notifier);
    try {
      final id = await playlistNotifier.addNewPlaylist(name);
      if (mounted) Navigator.pop(context, id);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Новый плейлист',
      content: MyInputWidget(controller: nameController, title: 'Название'),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: _busy ? null : () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Добавить',
          icon: Icons.add,
          expanded: false,
          isLoading: _busy,
          onPressed: _busy ? null : _add,
        ),
      ],
    );
  }
}
