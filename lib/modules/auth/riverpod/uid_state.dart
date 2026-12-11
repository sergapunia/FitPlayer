import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/core/riverpod/connectivity_provider.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final uidUserFirebase = StateNotifierProvider<AuthNotifier, String?>((ref) {
  return AuthNotifier(ref: ref);
});

class AuthNotifier extends StateNotifier<String?> {
  Ref ref;
  AuthNotifier({required this.ref})
    : super(FirebaseAuth.instance.currentUser?.uid) {

    FirebaseAuth.instance.authStateChanges().listen((User? user) async {
      if (isConnectInterner == false) {
        state = SharedService.pref.getString("uid");
      } else {
        if (user?.uid != null) {
          SharedService.pref.setString("uid", user!.uid);
        }
        state = user?.uid;
        ref.read(userInfoProvider.notifier).update((o) => user);
        UserModel? dataUser;
        if (state != null) {
          dataUser = await AuthRepo.userExist('Users', state!);
          // Гонка регистрации: Auth уже есть, Users/{uid} ещё пишется.
          // Без документа syncSubscription → USER_NOT_FOUND.
          if (dataUser == null && user?.email != null) {
            try {
              dataUser = await AuthRepo.setNewUserToDatabase(
                user!.email!,
                state!,
              );
              log('Users doc ensured for $state');
            } catch (e) {
              log('ensure Users doc failed: $e');
            }
          }
        }
        ref.read(userDataProvider.notifier).update((o) => dataUser);
        await ref.read(premiumProvider.notifier).init();
        log('Start state user:\nuid:$state\ninfo:$user\ndata:$dataUser');
      }
    });
  }
  void clear(){
    state = null;
  }
  void updateUid(String? uid){
    state = uid;
  }
}
