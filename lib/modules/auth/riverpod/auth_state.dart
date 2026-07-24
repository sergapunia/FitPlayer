import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref: ref),
);

class AuthNotifier extends StateNotifier<AuthState> {
  Ref ref;
  AuthNotifier({required this.ref})
    : super(AuthState(error: null, isLoading: false, isRegistrate: false));
  void initEmpty() {
    state = AuthState(error: null, isLoading: false, isRegistrate: false);
  }

  Future<bool> loginUser(String email, String password) async {
    if (_chekEmptyValidate(email, password)) {
      return false;
    }
    String result = _validateCodeErrors(
      await AuthRepo.loginUser(email, password),
    );
    if (result != "ok") {
      state = state.copyWith(error: result);
      return false;
    }
    return true;
  }

  Future<bool> registerUser(String email, String password) async {
    if (_chekEmptyValidate(email, password)) {
      return false;
    }
    String result = await AuthRepo.registerUser(email, password);
    if (result == "email-already-in-use") {
      return await loginUser(email, password);
    } else {
      result = _validateCodeErrors(result);
    }
    if (result != "ok") {
      state = state.copyWith(error: result);
      return false;
    }
    updateProvidersUser();
    return true;
  }

  Future<void> updateProvidersUser() async {
    ref.read(premiumProvider.notifier).init();
    String? id = ref.read(uidUserFirebase);
    if (id != null) {
      UserModel? user = await AuthRepo.userExist("Users", id);
      ref.read(userDataProvider.notifier).update((o) => user);
    }
  }

  String _validateCodeErrors(String error) {
    switch (error) {
      case "email-already-in-use":
        return "E-mail уже зарегестрирован";
      case "invalid-credential":
        return "Неверный логин пароль";
      case "wrong-password":
        return "Неверный пароль";
      case "weak-password":
        return "Слабый пароль";
      case "missing-email":
        return "Введите e-mail";
      case "user-not-found":
        return "Пользователь не найден";
      case "invalid-email":
        return "Неверный формат e-mail";
      default:
        return error;
    }
  }

  bool _chekEmptyValidate(String email, String password) {
    if (email.isEmpty || password.isEmpty) {
      state = state.copyWith(error: "Все поля должны быть заполнены");
      log("Empry fields auth");
      return true;
    }
    return false;
  }

  void changeMethod() {
    state = state.copyWith(isRegistrate: !state.isRegistrate);
  }

  Future<void> auth(String email, String password, BuildContext context) async {
    state = state.copyWith(isLoading: true);
    bool result = false;
    if (state.isRegistrate) {
      log("Start register user");
      result = await registerUser(email, password);
    } else {
      log("Start login user");
      result = await loginUser(email, password);
    }
    log("Result auth $result");
    state = state.copyWith(isLoading: false);
    if (result) {
      initEmpty();
      toYandexMain(context);
    }
  }
}

class AuthState {
  final bool isRegistrate;
  final bool isLoading;
  final String? error;
  AuthState({
    required this.isRegistrate,
    required this.isLoading,
    required this.error,
  });

  AuthState copyWith({bool? isRegistrate, bool? isLoading, String? error}) {
    return AuthState(
      isRegistrate: isRegistrate ?? this.isRegistrate,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}
