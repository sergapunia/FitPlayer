import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/presentation/widgets/sing_out_dialog.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:fitplayer_flutter/modules/support/presentation/widgets/report_problem_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  void signOut() {
    DialogService.showMyDialog(
      context,
      (dContext) => SignOutDialog(dialogContext: dContext),
    );
  }

  void delete() {
    DialogService.showMyDialog(context, (dContext) => DeleteAccountDialog());
  }

  void reportProblem() {
    showReportProblemDialog(context);
  }

  @override
  Widget build(BuildContext context) {
    UserModel? user = ref.watch(userDataProvider);
    return Scaffold(
      body: Center(
        child:
            user == null
                ? Text(
                  "Ошибка загрузки профиля.",
                  style: TextStyle(color: Colors.grey.shade300),
                )
                : Column(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          iconBody(),
                          Padding(
                            padding: EdgeInsetsGeometry.symmetric(vertical: 12),
                            child: Text(
                              user.email,
                              style: TextStyle(color: Colors.grey.shade500),
                            ),
                          ),
                          signOutBody(),
                          const SizedBox(height: 16),
                          reportProblemBody(),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsetsGeometry.only(bottom: 12),
                      child: deleteAccountBody(),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget reportProblemBody() {
    return GestureDetector(
      onTap: reportProblem,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.blueGrey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blueGrey.shade200),
        ),
        child: const Text(
          'Сообщить о проблеме',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }

  Widget deleteAccountBody() {
    return GestureDetector(
      onTap: () {
        delete();
      },
      child: Text(
        "Удалить аккаунт",
        style: TextStyle(
          color: Colors.red.shade300.withAlpha(200),
          fontSize: 18,
        ),
      ),
    );
  }

  Widget iconBody() {
    return Container(
      height: 60,
      width: 60,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(100)),
      child: ClipRRect(
        borderRadius: BorderRadiusGeometry.circular(100),
        child: Image.asset("assets/icon.jpeg", fit: BoxFit.cover),
      ),
    );
  }

  Widget signOutBody() {
    return GestureDetector(
      onTap: () {
        signOut();
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("Выйти"),
          Icon(Icons.exit_to_app, color: Colors.grey.withAlpha(100)),
        ],
      ),
    );
  }
}
