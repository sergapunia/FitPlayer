import 'dart:async';

import 'package:fitplayer_flutter/core/ui_kit/ui_kit.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/riverpod/user_info_provider.dart';
import 'package:fitplayer_flutter/modules/profile/domain/services/telegram_nick_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Поле ника Telegram с авто-`@` и debounce-сохранением в Firebase.
class TelegramNickField extends ConsumerStatefulWidget {
  const TelegramNickField({super.key, this.onSaved});

  final VoidCallback? onSaved;

  @override
  ConsumerState<TelegramNickField> createState() => _TelegramNickFieldState();
}

class _TelegramNickFieldState extends ConsumerState<TelegramNickField> {
  late final TextEditingController _controller;
  Timer? _debounce;
  bool _saving = false;
  bool _syncingFromUser = false;

  @override
  void initState() {
    super.initState();
    final nick = ref.read(userDataProvider)?.telegramNick ?? '';
    _controller = TextEditingController(text: nick);
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (_syncingFromUser) return;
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
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _save);
  }

  Future<void> _save() async {
    final normalized = UserModel.normalizeTelegramNick(_controller.text);
    final current = ref.read(userDataProvider)?.telegramNick ?? '';
    if (normalized == current) return;

    setState(() => _saving = true);
    final container = ProviderScope.containerOf(context);
    final ok = await TelegramNickService.save(container, normalized);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      _syncingFromUser = true;
      if (_controller.text != normalized) {
        _controller.text = normalized;
      }
      _syncingFromUser = false;
      widget.onSaved?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userDataProvider, (prev, next) {
      final remote = next?.telegramNick ?? '';
      if (remote != UserModel.normalizeTelegramNick(_controller.text) &&
          !_saving) {
        _syncingFromUser = true;
        _controller.text = remote;
        _syncingFromUser = false;
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Никнейм Telegram', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xxs),
        TextField(
          controller: _controller,
          keyboardType: TextInputType.text,
          style: AppTypography.body,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            hintText: '@username',
            suffixIcon: _saving
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
