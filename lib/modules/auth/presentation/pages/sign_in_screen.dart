import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/routes/go_router_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/auth_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Не показываем блок подтверждения сразу: если сессия без verify —
    // выходим и оставляем чистый вход/регистрацию.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authProvider.notifier).resetToCredentialsForm();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
        children: [
          const SizedBox(height: 100),
          Text(
            state.awaitingEmailVerification
                ? 'Подтвердите почту'
                : 'Добро пожаловать.',
            textAlign: TextAlign.center,
            style: AppTypography.h1,
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (state.awaitingEmailVerification)
            _verificationStep(state)
          else
            _credentialsStep(state),
          if (state.error != null && state.error!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              state.error!,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _credentialsStep(AuthState state) {
    return Column(
      children: [
        AppTextField(
          controller: _emailController,
          hint: 'Email',
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [
            AutofillHints.username,
            AutofillHints.email,
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          controller: _passwordController,
          hint: 'Пароль',
          obscureText: true,
          keyboardType: TextInputType.visiblePassword,
          autofillHints: const [AutofillHints.password],
        ),
        if (!state.isRegistrate)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: state.isLoading
                  ? null
                  : () {
                      ref.read(authProvider.notifier).sendPasswordReset(
                            _emailController.text,
                          );
                    },
              child: Text(
                'Забыли пароль?',
                style: AppTypography.caption.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        else
          const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          label: state.isLoading
              ? 'Подождите...'
              : state.isRegistrate
                  ? 'Зарегистрироваться'
                  : 'Войти',
          isLoading: state.isLoading,
          onPressed: state.isLoading
              ? null
              : () {
                  ref.read(authProvider.notifier).auth(
                        _emailController.text,
                        _passwordController.text,
                        context,
                      );
                },
        ),
        const SizedBox(height: AppSpacing.md),
        AppSecondaryButton(
          label: state.isRegistrate
              ? 'Есть аккаунт? Войти'
              : 'Нет аккаунта? Зарегистрироваться',
          onPressed: state.isLoading
              ? null
              : () {
                  ref.read(authProvider.notifier).changeMethod();
                },
        ),
        if (state.infoMessage != null && state.infoMessage!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            state.infoMessage!,
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: AppColors.success),
          ),
        ],
      ],
    );
  }

  Widget _verificationStep(AuthState state) {
    final email = state.pendingEmail ??
        FirebaseAuth.instance.currentUser?.email ??
        _emailController.text.trim();
    return Column(
      children: [
        Text(
          state.verificationJustSent
              ? 'Мы отправили письмо со ссылкой на подтверждение'
              : 'Чтобы войти, подтвердите адрес почты',
          textAlign: TextAlign.center,
          style: AppTypography.body,
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            email,
            textAlign: TextAlign.center,
            style: AppTypography.h3,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          'Откройте письмо, перейдите по ссылке, затем нажмите кнопку ниже.',
          textAlign: TextAlign.center,
          style: AppTypography.caption,
        ),
        if (state.infoMessage != null && state.infoMessage!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            state.infoMessage!,
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: AppColors.success),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppPrimaryButton(
          label: 'Я подтвердил почту',
          isLoading: state.isLoading,
          onPressed: state.isLoading
              ? null
                  : () async {
                      final ok =
                          await ref.read(authProvider.notifier).checkEmailVerified();
                      if (!mounted) return;
                      if (ok) {
                        ref.read(authProvider.notifier).initEmpty();
                        toYandexMain(context);
                      }
                    },
        ),
        const SizedBox(height: AppSpacing.md),
        AppSecondaryButton(
          label: 'Отправить письмо ещё раз',
          onPressed: state.isLoading
              ? null
              : () {
                  ref.read(authProvider.notifier).resendVerificationEmail();
                },
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: state.isLoading
              ? null
              : () {
                  ref.read(authProvider.notifier).backToCredentialsForm();
                },
          child: Text(
            'Назад ко входу',
            style: AppTypography.buttonSecondary,
          ),
        ),
      ],
    );
  }
}
