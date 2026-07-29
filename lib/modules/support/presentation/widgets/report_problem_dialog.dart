import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/support/domain/repository/support_api_repo.dart';
import 'package:fitplayer_flutter/modules/support/domain/use_case/build_report_payload_use_case.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReportProblemDialog extends ConsumerStatefulWidget {
  const ReportProblemDialog({super.key});

  @override
  ConsumerState<ReportProblemDialog> createState() => _ReportProblemDialogState();
}

class _ReportProblemDialogState extends ConsumerState<ReportProblemDialog> {
  final _commentController = TextEditingController();
  final _telegramController = TextEditingController();
  final _payloadBuilder = const BuildReportPayloadUseCase();
  bool _loading = false;

  @override
  void dispose() {
    _commentController.dispose();
    _telegramController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);

    try {
      final authUser = FirebaseAuth.instance.currentUser;
      final logFile = await SessionLogService.instance.ensureFile();
      final payload = _payloadBuilder.build(
        comment: _commentController.text,
        telegramRaw: _telegramController.text,
        uid: ref.read(uidUserFirebase),
        authUid: authUser?.uid,
        authEmail: authUser?.email,
        authPhone: authUser?.phoneNumber,
        userData: ref.read(userDataProvider),
        premium: ref.read(premiumProvider),
        logFilePath: logFile.path,
      );

      appLog(
        'User submitted problem report telegram=${payload.telegram.isEmpty ? '-' : payload.telegram} commentEmpty=${payload.comment.isEmpty}',
        name: 'support',
      );

      final result = await SupportApiRepo().sendReport(
        comment: payload.comment,
        telegram: payload.telegram,
        userId: payload.userId,
        email: payload.email,
        phone: payload.phone,
        platform: payload.platform,
        appVersion: payload.appVersion,
        subscriptionInfo: payload.subscriptionInfo,
        logFilePath: payload.logFilePath,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.success
                ? 'Спасибо! Сообщение отправлено.'
                : 'Не удалось отправить: ${result.message}',
          ),
        ),
      );
    } catch (e, st) {
      appLog(
        'Report dialog submit failed: $e',
        name: 'support',
        level: 'error',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Связь с разработчиком',
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              controller: _commentController,
              hint: 'Ошибка, идея или предложение',
              maxLines: 4,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _telegramController,
              hint: '@username',
            ),
          ],
        ),
      ),
      actions: [
        AppSecondaryButton(
          label: 'Отмена',
          expanded: false,
          onPressed: _loading ? null : () => Navigator.pop(context),
        ),
        AppPrimaryButton(
          label: 'Отправить',
          expanded: false,
          isLoading: _loading,
          onPressed: _loading ? null : _submit,
        ),
      ],
    );
  }
}

void showReportProblemDialog(BuildContext context) {
  DialogService.showMyDialog(
    context,
    (_) => const ReportProblemDialog(),
  );
}
