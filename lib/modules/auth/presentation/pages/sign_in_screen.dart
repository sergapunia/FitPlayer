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
  Widget build(BuildContext context) {
    AuthState state = ref.watch(authProvider);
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
                : () async {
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
                : 'Нет аккаутна? Зарегистрироваться',
            onPressed: () async {
              ref.read(authProvider.notifier).changeMethod();
            },
          ),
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
