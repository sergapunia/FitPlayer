import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/profile/domain/services/telegram_nick_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Диалог обязательного ника Telegram перед публикацией плейлиста.
/// Возвращает `true`, если ник сохранён; `false` если закрыли без сохранения.
Future<bool> showRequireTelegramDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => const _RequireTelegramDialog(),
  );
  return result == true;
}

class _RequireTelegramDialog extends ConsumerStatefulWidget {
  const _RequireTelegramDialog();

  @override
  ConsumerState<_RequireTelegramDialog> createState() =>
      _RequireTelegramDialogState();
}

class _RequireTelegramDialogState extends ConsumerState<_RequireTelegramDialog> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _controller.addListener(() {
      final text = _controller.text;
      if (text.isNotEmpty && !text.startsWith('@')) {
        final sel = _controller.selection;
        _controller.value = TextEditingValue(
          text: '@$text',
          selection: TextSelection.collapsed(
            offset: (sel.baseOffset + 1).clamp(1, text.length + 1),
          ),
        );
        return;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _canSave {
    final n = UserModel.normalizeTelegramNick(_controller.text);
    return n.isNotEmpty;
  }

  Future<void> _save() async {
    if (!_canSave || _saving) return;
    setState(() => _saving = true);
    final container = ProviderScope.containerOf(context);
    final ok = await TelegramNickService.save(container, _controller.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить ник')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogShell(
      title: 'Telegram',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Чтобы публиковать плейлисты, укажите ник телеграм в формате @username',
            style: AppTypography.bodyRegular,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.text,
            style: AppTypography.body,
            textCapitalization: TextCapitalization.none,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(hintText: '@username'),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: AppSpacing.md),
          AppPrimaryButton(
            label: 'Сохранить',
            isLoading: _saving,
            onPressed: _canSave ? _save : null,
          ),
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
        ],
      ),
    );
  }
}
