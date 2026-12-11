// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:fitplayer_flutter/core/riverpod/connectivity_provider.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/local_datasource/domain/use_case/local_data_use_case.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';

final localDataProvider =
    StateNotifierProvider<LocalDataNotifier, LocalDataState>((ref) {
      final notif = LocalDataNotifier(ref: ref);
      ref.listen(userDataProvider, (old, newData) {
        notif.setUserData(newData);
      });
      ref.listen(uidUserFirebase, (old, newData) {
        notif.setIdUser(newData);
      });
      return notif;
    });

class LocalDataNotifier extends StateNotifier<LocalDataState> {
  Ref ref;
  LocalDataNotifier({required this.ref})
    : super(LocalDataState(localUserData: null, uidUser: null)) {
    // init();
  }
  void init() {
    state = state.copyWith(
      localUserData: LocalDataUseCase.getUserData(),
      uidUser: LocalDataUseCase.getUidUser(),
    );
    if (isConnectInterner != true) {
      ref.read(userDataProvider.notifier).update((o) => state.localUserData);
      ref.read(uidUserFirebase.notifier).updateUid(state.uidUser);
    }
  }

  Future<void> setUserData(UserModel? user) async {
    await LocalDataUseCase.saveUserData(user);
    init();
  }

  Future<void> setIdUser(String? id) async {
    await LocalDataUseCase.saveIdUser(id);
    init();
  }
}

class LocalDataState {
  final UserModel? localUserData;
  final String? uidUser;
  LocalDataState({required this.localUserData, required this.uidUser});
  LocalDataState copyWith({UserModel? localUserData, String? uidUser}) {
    return LocalDataState(
      localUserData: localUserData ?? this.localUserData,
      uidUser: uidUser ?? this.uidUser,
    );
  }
}
