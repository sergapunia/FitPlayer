import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/dialog_service.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/uid_state.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/payment/riverpod/premium_state.dart';
import 'package:fitplayer_flutter/modules/support/domain/repository/support_api_repo.dart';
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
  bool _loading = false;

  @override
  void dispose() {
    _commentController.dispose();
    _telegramController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final comment = _commentController.text.trim();
    var telegram = _telegramController.text.trim();
    if (telegram.isNotEmpty && !telegram.startsWith('@')) {
      telegram = '@$telegram';
    }

    setState(() => _loading = true);

    try {
      final userData = ref.read(userDataProvider);
      final uid = ref.read(uidUserFirebase);
      final authUser = FirebaseAuth.instance.currentUser;
      final premium = ref.read(premiumProvider);
      final logFile = await SessionLogService.instance.ensureFile();

      final subscriptionInfo = userData?.subscription == null
          ? 'нет'
          : '${userData!.subscription!.name}, active=${userData.subscription!.isActive}, '
              'autoRenew=${userData.subscription!.autoRenew}, '
              'end=${userData.subscription!.dateEnd}, '
              'premium=${premium.isPremium}';

      appLog(
        'User submitted problem report telegram=${telegram.isEmpty ? '-' : telegram} commentEmpty=${comment.isEmpty}',
        name: 'support',
      );

      final result = await SupportApiRepo().sendReport(
        comment: comment,
        telegram: telegram,
        userId: uid ?? authUser?.uid ?? '',
        email: userData?.email ?? authUser?.email ?? '',
        phone: authUser?.phoneNumber ?? '',
        platform: Platform.operatingSystem,
        appVersion: '1.0.3+3',
        subscriptionInfo: subscriptionInfo,
        logFilePath: logFile.path,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.success
                ? 'Спасибо! Отчёт отправлен разработчикам.'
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
    return AlertDialog(
      title: const Text('Сообщить о проблеме'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _commentController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Комментарий (необязательно)',
                hintText: 'Опишите, что произошло',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _telegramController,
              decoration: const InputDecoration(
                labelText: 'Телеграм (необязательно)',
                hintText: '@username',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Разработчикам будет отправлен журнал сессии для быстрого устранения проблемы.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Отправить'),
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
