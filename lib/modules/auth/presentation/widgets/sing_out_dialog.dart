import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SignOutDialog extends ConsumerStatefulWidget {
  SignOutDialog({super.key, required this.dialogContext});
  BuildContext dialogContext;
  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _SignOutDialogState();
}

class _SignOutDialogState extends ConsumerState<SignOutDialog> {
  void signOut() async {
    await FirebaseAuth.instance.signOut();
    ref.read(uidUserFirebase.notifier).clear();
    toAuth(widget.dialogContext);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Text("Вы уверены,что хотите выйти из аккаунта?"),
      actions: [
        ElevatedButton(
          onPressed: () {
            signOut();
          },
          child: Text("Выйти"),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: Text("Отмена"),
        ),
      ],
    );
  }
}
