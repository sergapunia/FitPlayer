import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/riverpod/theme_mode_provider.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/presentation/widgets/sing_out_dialog.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/premium_status_card.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/telegram_nick_field.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/theme_mode_setting.dart';
import 'package:fitplayer_flutter/modules/profile/presentation/widgets/track_delay_setting.dart';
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
    ref.watch(themeModeProvider);
    Theme.of(context).brightness;
    final user = ref.watch(userDataProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: user == null
          ? Center(
              child: Text(
                'Ошибка загрузки профиля.',
                style: AppTypography.caption,
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.page,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.xl),
                  Center(child: iconBody()),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      user.email,
                      textAlign: TextAlign.center,
                      style: AppTypography.caption,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const PremiumStatusCard(),
                  const SizedBox(height: AppSpacing.lg),
                  const ThemeModeSetting(),
                  const SizedBox(height: AppSpacing.lg),
                  const TelegramNickField(),
                  const SizedBox(height: AppSpacing.lg),
                  const TrackDelaySetting(),
                  const SizedBox(height: AppSpacing.lg),
                  _actionTile(
                    icon: Icons.forum_outlined,
                    label: 'Связь с разработчиком',
                    onTap: reportProblem,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _actionTile(
                    icon: Icons.logout_rounded,
                    label: 'Выйти',
                    onTap: signOut,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _actionTile(
                    icon: Icons.delete_outline_rounded,
                    label: 'Удалить аккаунт',
                    danger: true,
                    onTap: delete,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final color = danger ? AppColors.danger : AppColors.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.input,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.input,
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.softSm,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: danger
                      ? AppColors.danger.withValues(alpha: 0.1)
                      : AppColors.softFill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.secondaryText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget iconBody() {
    return Container(
      height: 72,
      width: 72,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        boxShadow: AppShadows.softSm,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(100),
        child: Image.asset('assets/icon.jpeg', fit: BoxFit.cover),
      ),
    );
  }
}
