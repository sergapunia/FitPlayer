import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SignOutDialog extends ConsumerStatefulWidget {
  const SignOutDialog({super.key, required this.dialogContext});
  final BuildContext dialogContext;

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
    return AppDialogShell(
      title: 'Выход',
      content: Text(
        'Вы уверены, что хотите выйти из аккаунта?',
        textAlign: TextAlign.center,
        style: AppTypography.bodyRegular,
      ),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Выйти',
          expanded: false,
          onPressed: signOut,
        ),
      ],
    );
  }
}
