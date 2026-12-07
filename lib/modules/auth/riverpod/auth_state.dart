import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/repository/auth_repo.dart';
import 'package:fitplayer_flutter/modules/auth/domain/services/auth_error_mapper.dart';
import 'package:fitplayer_flutter/modules/auth/domain/use_case/firebase_auth_service.dart';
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
  final AuthErrorMapper _errorMapper = const AuthErrorMapper();

  AuthNotifier({required this.ref})
      : super(
          const AuthState(
            error: null,
            isLoading: false,
            isRegistrate: false,
            awaitingEmailVerification: false,
            verificationJustSent: false,
            pendingEmail: null,
            infoMessage: null,
          ),
        );

  void initEmpty() {
    state = const AuthState(
      error: null,
      isLoading: false,
      isRegistrate: false,
      awaitingEmailVerification: false,
      verificationJustSent: false,
      pendingEmail: null,
      infoMessage: null,
    );
  }

  /// Чистая форма входа: незавершённую verify-сессию сбрасываем.
  Future<void> resetToCredentialsForm() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.emailVerified) {
      try {
        await FirebaseAuthService.shared.signOut();
      } catch (_) {}
      ref.read(uidUserFirebase.notifier).clear();
    }
    initEmpty();
  }

  Future<void> backToCredentialsForm() async {
    try {
      await FirebaseAuthService.shared.signOut();
    } catch (_) {}
    ref.read(uidUserFirebase.notifier).clear();
    initEmpty();
  }

  Future<bool> loginUser(String email, String password) async {
    if (_validateCredentials(email, password, forRegister: false)) {
      return false;
    }
    final code = await AuthRepo.loginUser(email.trim(), password);
    final result = _errorMapper.map(code);
    if (result != 'ok') {
      state = state.copyWith(
        error: result,
        awaitingEmailVerification: false,
        verificationJustSent: false,
        infoMessage: null,
      );
      return false;
    }
    return true;
  }

  Future<bool> registerUser(String email, String password) async {
    if (_validateCredentials(email, password, forRegister: true)) {
      return false;
    }
    final code = await AuthRepo.registerUser(email.trim(), password);
    if (code == 'email-already-in-use') {
      state = state.copyWith(
        error: _errorMapper.map(code),
        awaitingEmailVerification: false,
        verificationJustSent: false,
        infoMessage: null,
      );
      return false;
    }
    if (code == 'verify-email-sent') {
      // false = не уходим на главный экран; ждём подтверждения почты.
      // Это успех регистрации, не «Result auth failed».
      state = state.copyWith(
        awaitingEmailVerification: true,
        verificationJustSent: true,
        pendingEmail: email.trim(),
        error: null,
        infoMessage: 'Письмо для подтверждения отправлено на почту',
      );
      return false;
    }
    final result = _errorMapper.map(code);
    if (result != 'ok') {
      state = state.copyWith(error: result, infoMessage: null);
      return false;
    }
    await updateProvidersUser();
    return true;
  }

  Future<void> resendVerificationEmail() async {
    state = state.copyWith(isLoading: true, error: null, infoMessage: null);
    final code = await AuthRepo.resendVerificationEmail();
    final ok = code == 'verify-email-sent' || code == 'ok';
    state = state.copyWith(
      isLoading: false,
      awaitingEmailVerification: true,
      verificationJustSent: ok,
      infoMessage: ok ? 'Письмо отправлено повторно' : null,
      error: ok ? null : _errorMapper.map(code),
    );
  }

  Future<bool> checkEmailVerified() async {
    state = state.copyWith(isLoading: true, error: null);
    final ok = await AuthRepo.refreshEmailVerified();
    state = state.copyWith(isLoading: false);
    if (!ok) {
      state = state.copyWith(
        error: 'Почта ещё не подтверждена. Проверьте письмо и попробуйте снова',
        awaitingEmailVerification: true,
      );
      return false;
    }
    state = state.copyWith(
      awaitingEmailVerification: false,
      verificationJustSent: false,
      infoMessage: null,
      error: null,
    );
    await updateProvidersUser();
    return true;
  }

  Future<void> sendPasswordReset(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(error: 'Введите e-mail для сброса пароля');
      return;
    }
    state = state.copyWith(isLoading: true, error: null, infoMessage: null);
    final code = await AuthRepo.sendPasswordReset(trimmed);
    final mapped = _errorMapper.map(code);
    state = state.copyWith(
      isLoading: false,
      infoMessage: code == 'reset-email-sent' ? mapped : null,
      error: code == 'reset-email-sent' ? null : mapped,
    );
  }

  Future<void> updateProvidersUser() async {
    String? id = ref.read(uidUserFirebase);
    if (id != null) {
      UserModel? user = await AuthRepo.userExist('Users', id);
      ref.read(userDataProvider.notifier).update((o) => user);
    }
    await ref.read(premiumProvider.notifier).init();
  }

  /// true = есть ошибка валидации (не вызывать Firebase).
  bool _validateCredentials(
    String email,
    String password, {
    required bool forRegister,
  }) {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      state = state.copyWith(error: 'Все поля должны быть заполнены');
      log('Empty fields auth');
      return true;
    }
    if (!trimmedEmail.contains('@') || !trimmedEmail.contains('.')) {
      state = state.copyWith(error: 'Неверный формат e-mail');
      return true;
    }
    if (forRegister && password.length < 6) {
      state = state.copyWith(
        error: 'Пароль должен быть не менее 6 символов',
      );
      log('Weak password rejected client-side');
      return true;
    }
    return false;
  }

  void changeMethod() {
    state = state.copyWith(
      isRegistrate: !state.isRegistrate,
      error: null,
      infoMessage: null,
      awaitingEmailVerification: false,
      verificationJustSent: false,
    );
  }

  Future<void> auth(String email, String password, BuildContext context) async {
    state = state.copyWith(
      isLoading: true,
      error: null,
      infoMessage: null,
    );
    bool result = false;
    if (state.isRegistrate) {
      log('Start register user');
      result = await registerUser(email, password);
    } else {
      log('Start login user');
      result = await loginUser(email, password);
    }
    final awaitingVerify = state.awaitingEmailVerification;
    log(
      awaitingVerify
          ? 'Result auth awaiting email verification'
          : 'Result auth $result',
    );
    state = state.copyWith(isLoading: false);
    if (result && context.mounted) {
      initEmpty();
      toYandexMain(context);
    }
  }
}

class AuthState {
  final bool isRegistrate;
  final bool isLoading;
  final String? error;
  final bool awaitingEmailVerification;
  final bool verificationJustSent;
  final String? pendingEmail;
  final String? infoMessage;

  const AuthState({
    required this.isRegistrate,
    required this.isLoading,
    required this.error,
    this.awaitingEmailVerification = false,
    this.verificationJustSent = false,
    this.pendingEmail,
    this.infoMessage,
  });

  static const _unset = Object();

  AuthState copyWith({
    bool? isRegistrate,
    bool? isLoading,
    Object? error = _unset,
    bool? awaitingEmailVerification,
    bool? verificationJustSent,
    Object? pendingEmail = _unset,
    Object? infoMessage = _unset,
  }) {
    return AuthState(
      isRegistrate: isRegistrate ?? this.isRegistrate,
      isLoading: isLoading ?? this.isLoading,
      error: identical(error, _unset) ? this.error : error as String?,
      awaitingEmailVerification:
          awaitingEmailVerification ?? this.awaitingEmailVerification,
      verificationJustSent: verificationJustSent ?? this.verificationJustSent,
      pendingEmail: identical(pendingEmail, _unset)
          ? this.pendingEmail
          : pendingEmail as String?,
      infoMessage: identical(infoMessage, _unset)
          ? this.infoMessage
          : infoMessage as String?,
    );
  }
}
