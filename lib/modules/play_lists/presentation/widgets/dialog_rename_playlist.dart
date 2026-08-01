import 'package:fitplayer_flutter/core/presentation/widgets/my_input_widget.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/play_lists/riverpod/playlists_stat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DialogRenamePlaylist extends ConsumerStatefulWidget {
  const DialogRenamePlaylist({
    super.key,
    required this.playlistId,
    required this.currentName,
  });

  final String playlistId;
  final String currentName;

  @override
  ConsumerState<DialogRenamePlaylist> createState() =>
      _DialogRenamePlaylistState();
}

class _DialogRenamePlaylistState extends ConsumerState<DialogRenamePlaylist> {
  late final TextEditingController _controller;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _controller.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(playlistProvider.notifier)
          .renamePlaylist(widget.playlistId, name);
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Переименовать',
      content: MyInputWidget(controller: _controller, title: 'Название'),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: _busy ? null : () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Сохранить',
          icon: Icons.check,
          expanded: false,
          isLoading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}
