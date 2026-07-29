import 'package:fitplayer_flutter/core/presentation/widgets/my_input_widget.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  TextEditingController passwordController = TextEditingController();

  void deleteAccount() async {
    bool res = await AuthRepo.deleteUser(
      ref.read(uidUserFirebase)!,
      ref.read(userDataProvider)!.email,
      passwordController.text,
    );
    if (context.mounted && res) {
      toAuth(context);
    } else if (res != true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ошибка при удалении аккаунта.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Удаление аккаунта',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Вы уверены, что хотите удалить аккаунт?\nВсе ваши данные будут утеряны.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyRegular,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: MyInputWidget(
              controller: passwordController,
              title: 'Пароль аккаунта',
            ),
          ),
        ],
      ),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Удалить',
          expanded: false,
          onPressed: deleteAccount,
        ),
      ],
    );
  }
}
