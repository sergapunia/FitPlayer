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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authProvider.notifier).syncPendingVerificationFromSession();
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
            'Добро пожаловать.',
            textAlign: TextAlign.center,
            style: AppTypography.h1,
          ),
          const SizedBox(height: AppSpacing.xxl),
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
          if (state.awaitingEmailVerification) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Мы отправили письмо со ссылкой для подтверждения. '
              'Откройте почту, подтвердите адрес, затем нажмите кнопку ниже.',
              textAlign: TextAlign.center,
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSecondaryButton(
              label: 'Отправить письмо ещё раз',
              onPressed: state.isLoading
                  ? null
                  : () {
                      ref.read(authProvider.notifier).resendVerificationEmail();
                    },
            ),
            const SizedBox(height: AppSpacing.sm),
            AppPrimaryButton(
              label: 'Я подтвердил почту',
              isLoading: state.isLoading,
              onPressed: state.isLoading
                  ? null
                  : () async {
                      final ok = await ref
                          .read(authProvider.notifier)
                          .checkEmailVerified();
                      if (!context.mounted) return;
                      if (ok) {
                        ref.read(authProvider.notifier).initEmpty();
                        toYandexMain(context);
                      }
                    },
            ),
          ],
          if (state.infoMessage != null && state.infoMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              state.infoMessage!,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: AppColors.success),
            ),
          ],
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
}
